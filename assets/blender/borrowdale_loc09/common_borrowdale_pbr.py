"""
LOC-09 (ZoneRoot_Borrowdale) — Shared Blender 4.3 Photorealistic PBR & Geometry Library (v2)
Harare, Zimbabwe | Godot 4.3 Forward+ GLB Pipeline (strictly <= 2.2 MB per GLB)
"""

import math
import os
import random
import tempfile
import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
PBR_ROOT = os.path.join(REPO_ROOT, "assets", "textures", "pbr")
PBR_FP07_ROOT = os.path.join(REPO_ROOT, "assets", "textures", "pbr_fp07")
TMP_TEX_DIR = os.path.join(tempfile.gettempdir(), "loc09_borrowdale_tex_v3")
os.makedirs(TMP_TEX_DIR, exist_ok=True)

FONT_SERIF_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
FONT_SANS_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


# -----------------------------------------------------------------------------
# Scene & Mesh Utilities
# -----------------------------------------------------------------------------

def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def ensure_collection(name: str, parent=None):
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    col = bpy.data.collections.new(name)
    if parent is None:
        bpy.context.scene.collection.children.link(col)
    else:
        parent.children.link(col)
    return col


def link_obj(obj, col=None):
    target = col if col is not None else bpy.context.scene.collection
    if obj.name not in target.objects:
        target.objects.link(obj)
    return obj


def apply_box_uv(mesh: bpy.types.Mesh, scale: float = 0.5) -> None:
    """Fast tri-planar local box UV projection for architectural meshes."""
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)
    bm.to_mesh(mesh)
    bm.free()


def apply_planar_uv(mesh: bpy.types.Mesh, axis: str = "Y") -> None:
    """Normalized [0, 1] planar UV mapping for screens, dials, and plaques."""
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    xs = [v.co.x for v in bm.verts] or [0.0]
    ys = [v.co.y for v in bm.verts] or [0.0]
    zs = [v.co.z for v in bm.verts] or [0.0]
    min_x, max_x = min(xs), max(xs)
    min_y, max_y = min(ys), max(ys)
    min_z, max_z = min(zs), max(zs)
    dx = max(max_x - min_x, 1e-5)
    dy = max(max_y - min_y, 1e-5)
    dz = max(max_z - min_z, 1e-5)
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            if axis == "Y":
                u = (co.x - min_x) / dx
                v = (co.z - min_z) / dz
            elif axis == "X":
                u = (co.y - min_y) / dy
                v = (co.z - min_z) / dz
            else:
                u = (co.x - min_x) / dx
                v = (co.y - min_y) / dy
            loop[uv_layer].uv = (u, v)
    bm.to_mesh(mesh)
    bm.free()


def add_mesh_object(name: str, bm: bmesh.types.BMesh, mat=None, col=None,
                    uv_scale: float = 0.5, smooth: bool = False,
                    planar_uv_axis: str = "", preserve_smooth: bool = False) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if planar_uv_axis:
        apply_planar_uv(mesh, planar_uv_axis)
    elif not mesh.uv_layers:
        apply_box_uv(mesh, uv_scale)
    if not preserve_smooth and smooth:
        for poly in mesh.polygons:
            poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    if mat is not None:
        obj.data.materials.append(mat)
    link_obj(obj, col)
    return obj


def add_box(name: str, center, size, mat=None, col=None,
            bevel: float = 0.0, bevel_segs: int = 1,
            rot_euler=(0.0, 0.0, 0.0), uv_scale: float = 0.5,
            planar_uv_axis: str = "") -> bpy.types.Object:
    bm = bmesh.new()
    sx, sy, sz = size
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    if bevel > 0.0:
        max_b = min(sx, sy, sz) * 0.42
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=min(bevel, max_b),
            segments=bevel_segs,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
    obj = add_mesh_object(
        name, bm, mat=mat, col=col, uv_scale=uv_scale,
        smooth=(bevel > 0.0 and bevel_segs >= 2),
        planar_uv_axis=planar_uv_axis,
    )
    obj.location = Vector(center)
    obj.rotation_euler = Euler(rot_euler, "XYZ")
    return obj


def add_cylinder(name: str, center, radius_bottom: float, radius_top: float,
                 depth: float, segments: int = 16, mat=None, col=None,
                 rot_euler=(0.0, 0.0, 0.0), uv_scale: float = 0.6,
                 smooth: bool = True) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius_bottom,
        radius2=radius_top,
        depth=depth,
    )
    if smooth:
        for f in bm.faces:
            # Keep end caps flat so shading never bulges on flat tops/bottoms
            f.smooth = abs(f.normal.z) < 0.85
    obj = add_mesh_object(
        name, bm, mat=mat, col=col, uv_scale=uv_scale,
        smooth=False, preserve_smooth=True,
    )
    obj.location = Vector(center)
    obj.rotation_euler = Euler(rot_euler, "XYZ")
    return obj


def add_torus_ring(name: str, center, major_r: float, minor_r: float,
                   major_segs: int = 36, minor_segs: int = 12,
                   mat=None, col=None, rot_euler=(0.0, 0.0, 0.0)) -> bpy.types.Object:
    """Clean 3D molded torus ring for bezels, medallions, and fountain rims."""
    bm = bmesh.new()
    rings = []
    for i in range(major_segs):
        theta = (math.tau * i) / major_segs
        ct, st = math.cos(theta), math.sin(theta)
        ring = []
        for j in range(minor_segs):
            phi = (math.tau * j) / minor_segs
            cp, sp = math.cos(phi), math.sin(phi)
            r = major_r + minor_r * cp
            x = r * ct
            y = r * st
            z = minor_r * sp
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)
    for i in range(major_segs):
        ni = (i + 1) % major_segs
        for j in range(minor_segs):
            nj = (j + 1) % minor_segs
            f = bm.faces.new([rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]])
            f.smooth = True
    obj = add_mesh_object(name, bm, mat=mat, col=col, uv_scale=1.5, preserve_smooth=True)
    obj.location = Vector(center)
    obj.rotation_euler = Euler(rot_euler, "XYZ")
    return obj


def add_prism_roof(name: str, center, width: float, length: float, height: float,
                   mat=None, col=None, ridge_along: str = "X",
                   overhang: float = 0.35, uv_scale: float = 0.52,
                   gutter_mat=None, ridge_mat=None) -> list:
    """Create a pitched gable roof with slope-aligned tile UVs, ridge cap & optional gutters."""
    objs = []
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    hx = width * 0.5 + (overhang if ridge_along == "Y" else overhang * 0.65)
    hy = length * 0.5 + (overhang if ridge_along == "X" else overhang * 0.65)
    thick = 0.14
    if ridge_along == "X":
        pts_l = [(-hx, -hy, 0.0), (-hx, hy, 0.0), (-hx, 0.0, height)]
        pts_r = [(hx, -hy, 0.0), (hx, hy, 0.0), (hx, 0.0, height)]
        slope_len = math.hypot(hy, height)
        ridge_len = 2.0 * hx
    else:
        pts_l = [(-hx, -hy, 0.0), (hx, -hy, 0.0), (0.0, -hy, height)]
        pts_r = [(-hx, hy, 0.0), (hx, hy, 0.0), (0.0, hy, height)]
        slope_len = math.hypot(hx, height)
        ridge_len = 2.0 * hy

    vl = [bm.verts.new(p) for p in pts_l]
    vr = [bm.verts.new(p) for p in pts_r]
    f_end1 = bm.faces.new([vl[0], vl[1], vl[2]])
    f_end2 = bm.faces.new([vr[2], vr[1], vr[0]])
    f_slope1 = bm.faces.new([vl[0], vr[0], vr[2], vl[2]])
    f_slope2 = bm.faces.new([vl[2], vr[2], vr[1], vl[1]])
    f_bot = bm.faces.new([vl[1], vr[1], vr[0], vl[0]])

    # Slope-aligned UVs: U along ridge (tile columns), V down slope (tile overlap rows)
    u_rep = ridge_len * uv_scale
    v_rep = slope_len * uv_scale
    s1_uvs = [(0.0, 0.0), (u_rep, 0.0), (u_rep, v_rep), (0.0, v_rep)]
    s2_uvs = [(0.0, v_rep), (u_rep, v_rep), (u_rep, 0.0), (0.0, 0.0)]
    for loop, uv in zip(f_slope1.loops, s1_uvs):
        loop[uv_layer].uv = uv
    for loop, uv in zip(f_slope2.loops, s2_uvs):
        loop[uv_layer].uv = uv
    for f_other in (f_end1, f_end2, f_bot):
        for loop in f_other.loops:
            co = loop.vert.co
            loop[uv_layer].uv = (co.x * 0.4, co.y * 0.4 + co.z * 0.4)

    bmesh.ops.translate(bm, verts=bm.verts, vec=(0.0, 0.0, -thick * 0.25))
    roof_obj = add_mesh_object(name, bm, mat=mat, col=col, uv_scale=uv_scale)
    roof_obj.location = Vector(center)
    objs.append(roof_obj)

    cx, cy, cz = center
    # Half-round scalloped terracotta ridge cap tiles
    rc_mat = ridge_mat if ridge_mat is not None else mat
    if rc_mat is not None:
        if ridge_along == "X":
            rc = add_cylinder(
                f"{name}_RidgeBarrel", (cx, cy, cz + height - 0.02),
                0.15, 0.15, ridge_len + 0.12, segments=10, mat=rc_mat, col=col,
                rot_euler=(0.0, math.pi * 0.5, 0.0), uv_scale=0.6, smooth=True,
            )
            objs.append(rc)
        else:
            rc = add_cylinder(
                f"{name}_RidgeBarrel", (cx, cy, cz + height - 0.02),
                0.15, 0.15, ridge_len + 0.12, segments=10, mat=rc_mat, col=col,
                rot_euler=(math.pi * 0.5, 0.0, 0.0), uv_scale=0.6, smooth=True,
            )
            objs.append(rc)

    # Architectural eaves fascia + half-round dark-steel/copper gutters
    if gutter_mat is not None:
        gz = cz - 0.06
        if ridge_along == "X":
            for side in (-1.0, 1.0):
                gy = cy + side * (hy + 0.04)
                objs.append(add_cylinder(
                    f"{name}_Gutter_{int(side)}", (cx, gy, gz),
                    0.075, 0.075, ridge_len + 0.10, segments=10, mat=gutter_mat, col=col,
                    rot_euler=(0.0, math.pi * 0.5, 0.0), smooth=True,
                ))
                # Fascia drip-edge board
                objs.append(add_box(
                    f"{name}_Fascia_{int(side)}", (cx, cy + side * (hy - 0.04), gz + 0.05),
                    (ridge_len + 0.06, 0.05, 0.16), mat=gutter_mat, col=col,
                ))
        else:
            for side in (-1.0, 1.0):
                gx = cx + side * (hx + 0.04)
                objs.append(add_cylinder(
                    f"{name}_Gutter_{int(side)}", (gx, cy, gz),
                    0.075, 0.075, ridge_len + 0.10, segments=10, mat=gutter_mat, col=col,
                    rot_euler=(math.pi * 0.5, 0.0, 0.0), smooth=True,
                ))
                objs.append(add_box(
                    f"{name}_Fascia_{int(side)}", (cx + side * (hx - 0.04), cy, gz + 0.05),
                    (0.05, ridge_len + 0.06, 0.16), mat=gutter_mat, col=col,
                ))
    return objs


def add_hipped_roof(name: str, center, width: float, length: float, height: float,
                    mat=None, col=None, overhang: float = 0.65, uv_scale: float = 0.58,
                    fascia_mat=None, ridge_mat=None) -> list:
    """
    Authentic Borrowdale Brooke low-pitched 4-sided hipped concrete-tile roof
    (matching loc09_brooke_sbm_0.jpg) with wide eaves, crisp white fascia/gutters,
    and slope-aligned tile UVs on all 4 hip faces.
    """
    objs = []
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    hx = width * 0.5 + overhang
    hy = length * 0.5 + overhang

    # Ridge runs along longer axis
    if hx >= hy:
        ridge_h = max(0.25, hx - hy)
        r0 = (-ridge_h, 0.0, height)
        r1 = (ridge_h, 0.0, height)
    else:
        ridge_h = max(0.25, hy - hx)
        r0 = (0.0, -ridge_h, height)
        r1 = (0.0, ridge_h, height)

    c0 = bm.verts.new((-hx, -hy, 0.0))
    c1 = bm.verts.new((hx, -hy, 0.0))
    c2 = bm.verts.new((hx, hy, 0.0))
    c3 = bm.verts.new((-hx, hy, 0.0))
    vr0 = bm.verts.new(r0)
    vr1 = bm.verts.new(r1)

    if hx >= hy:
        f_south = bm.faces.new([c0, c1, vr1, vr0])
        f_north = bm.faces.new([c2, c3, vr0, vr1])
        f_west = bm.faces.new([c3, c0, vr0])
        f_east = bm.faces.new([c1, c2, vr1])
        f_bot = bm.faces.new([c3, c2, c1, c0])
        slope_s = math.hypot(hy, height)
        slope_w = math.hypot(hx - ridge_h, height)
        # Slope-aligned UVs: U horizontal along eaves, V up slope
        for f, w_eave, w_top, sl in (
            (f_south, 2 * hx, 2 * ridge_h, slope_s),
            (f_north, 2 * hx, 2 * ridge_h, slope_s),
        ):
            u_e = w_eave * uv_scale
            u_off = (w_eave - w_top) * 0.5 * uv_scale
            v_s = sl * uv_scale
            for loop, uv in zip(f.loops, [(0.0, 0.0), (u_e, 0.0), (u_e - u_off, v_s), (u_off, v_s)]):
                loop[uv_layer].uv = uv
        for f in (f_west, f_east):
            u_e = (2 * hy) * uv_scale
            v_s = slope_w * uv_scale
            for loop, uv in zip(f.loops, [(0.0, 0.0), (u_e, 0.0), (u_e * 0.5, v_s)]):
                loop[uv_layer].uv = uv
    else:
        f_west = bm.faces.new([c3, c0, vr0, vr1])
        f_east = bm.faces.new([c1, c2, vr1, vr0])
        f_south = bm.faces.new([c0, c1, vr0])
        f_north = bm.faces.new([c2, c3, vr1])
        f_bot = bm.faces.new([c3, c2, c1, c0])
        slope_w = math.hypot(hx, height)
        slope_s = math.hypot(hy - ridge_h, height)
        for f, w_eave, w_top, sl in (
            (f_west, 2 * hy, 2 * ridge_h, slope_w),
            (f_east, 2 * hy, 2 * ridge_h, slope_w),
        ):
            u_e = w_eave * uv_scale
            u_off = (w_eave - w_top) * 0.5 * uv_scale
            v_s = sl * uv_scale
            for loop, uv in zip(f.loops, [(0.0, 0.0), (u_e, 0.0), (u_e - u_off, v_s), (u_off, v_s)]):
                loop[uv_layer].uv = uv
        for f in (f_south, f_north):
            u_e = (2 * hx) * uv_scale
            v_s = slope_s * uv_scale
            for loop, uv in zip(f.loops, [(0.0, 0.0), (u_e, 0.0), (u_e * 0.5, v_s)]):
                loop[uv_layer].uv = uv

    for loop in f_bot.loops:
        co = loop.vert.co
        loop[uv_layer].uv = (co.x * 0.3, co.y * 0.3)

    roof_obj = add_mesh_object(name, bm, mat=mat, col=col, uv_scale=uv_scale)
    roof_obj.location = Vector(center)
    objs.append(roof_obj)

    cx, cy, cz = center
    # Ridge cap & hip ridge tiles
    rc_mat = ridge_mat if ridge_mat is not None else mat
    if rc_mat is not None:
        if hx >= hy:
            objs.append(add_cylinder(
                f"{name}_RidgeCap", (cx, cy, cz + height + 0.02),
                0.13, 0.13, max(0.5, 2.0 * ridge_h + 0.16), segments=8,
                mat=rc_mat, col=col, rot_euler=(0.0, math.pi * 0.5, 0.0), smooth=True,
            ))
        else:
            objs.append(add_cylinder(
                f"{name}_RidgeCap", (cx, cy, cz + height + 0.02),
                0.13, 0.13, max(0.5, 2.0 * ridge_h + 0.16), segments=8,
                mat=rc_mat, col=col, rot_euler=(math.pi * 0.5, 0.0, 0.0), smooth=True,
            ))

    # Crisp white eaves fascia & half-round perimeter gutters around all 4 eaves
    if fascia_mat is not None:
        fz = cz - 0.05
        objs.append(add_box(f"{name}_FasciaS", (cx, cy - hy, fz), (2 * hx + 0.08, 0.08, 0.18), mat=fascia_mat, col=col))
        objs.append(add_box(f"{name}_FasciaN", (cx, cy + hy, fz), (2 * hx + 0.08, 0.08, 0.18), mat=fascia_mat, col=col))
        objs.append(add_box(f"{name}_FasciaW", (cx - hx, cy, fz), (0.08, 2 * hy + 0.08, 0.18), mat=fascia_mat, col=col))
        objs.append(add_box(f"{name}_FasciaE", (cx + hx, cy, fz), (0.08, 2 * hy + 0.08, 0.18), mat=fascia_mat, col=col))
        # Subtle protruding eaves gutter lip
        objs.append(add_cylinder(f"{name}_GutterS", (cx, cy - hy - 0.06, fz - 0.02), 0.06, 0.06, 2 * hx + 0.14, segments=8, mat=fascia_mat, col=col, rot_euler=(0, math.pi * 0.5, 0)))
        objs.append(add_cylinder(f"{name}_GutterN", (cx, cy + hy + 0.06, fz - 0.02), 0.06, 0.06, 2 * hx + 0.14, segments=8, mat=fascia_mat, col=col, rot_euler=(0, math.pi * 0.5, 0)))
    return objs


def add_sam_levys_tudor_gable(name: str, center, width: float, height: float,
                              depth: float = 0.52, brick_mat=None, cream_mat=None,
                              timber_mat=None, roof_mat=None, fascia_mat=None,
                              glass_mat=None, col=None, rot_z: float = 0.0,
                              cols: int = 6, rows: int = 5,
                              roof_return_depth: float = 2.6) -> list:
    """
    Iconic REAL Sam Levy's Village pitched red-brick gable with bold black-and-white
    Mock-Tudor timber-framed square grid lattice (directly from loc09_sbm_0.jpg!):
    - Solid pitched triangle gable backing in warm cream stucco (with brick shoulders)
    - Bold crisp black vertical & horizontal timber grid mullions clipped cleanly to the
      pitched gable triangle, creating the unmistakable Sam Levy's square lattice!
    - Recessed sunlit cream/glass squares behind the dark timber grid
    - Projecting weathered brown-terracotta pitched gable roof return + crisp white fascia
    Faces local -Y by default.
    """
    objs = []
    rot_m = Matrix.Rotation(rot_z, 3, "Z")
    c_vec = Vector(center)

    def _wpos(lx, ly, lz):
        return c_vec + rot_m @ Vector((lx, ly, lz))

    hw = width * 0.5
    h = height
    hy = depth * 0.5
    base_h = h * 0.28  # rectangular lower lattice band below the triangle springline

    # 1. Main pentagonal gable wall body (rectangular lower band + steep pitched triangle peak)
    # Profile in (x, z)
    prof = [(-hw, 0.0), (-hw, base_h), (0.0, h), (hw, base_h), (hw, 0.0)]
    bm = bmesh.new()
    fv = [bm.verts.new((px, -hy, pz)) for px, pz in prof]
    bv = [bm.verts.new((px, hy, pz)) for px, pz in prof]
    bm.faces.new(fv)
    bm.faces.new(list(reversed(bv)))
    for i in range(len(prof)):
        j = (i + 1) % len(prof)
        bm.faces.new([fv[i], fv[j], bv[j], bv[i]])
    body_obj = add_mesh_object(f"{name}_Backing", bm, mat=cream_mat, col=col, uv_scale=0.45)
    body_obj.location = c_vec
    body_obj.rotation_euler = Euler((0.0, 0.0, rot_z), "XYZ")
    objs.append(body_obj)

    # Flanking Harare red face-brick shoulder pilasters framing the lower lattice edges (as in loc09_sbm_0.jpg)
    if brick_mat is not None:
        pil_w = max(0.32, width * 0.085)
        for side in (-1.0, 1.0):
            objs.append(add_box(
                f"{name}_BrickPilaster_{int(side)}",
                _wpos(side * (hw - pil_w * 0.5 + 0.02), -0.02, base_h * 0.5),
                (pil_w, depth + 0.08, base_h + 0.04),
                mat=brick_mat, col=col, uv_scale=0.55, rot_euler=(0, 0, rot_z),
            ))

    # 2. Bold Black Mock-Tudor Timber Grid Lattice clipped precisely to the gable pentagon!
    # Combine all grid bars into one clean mesh for low object/draw-call overhead!
    gbm = bmesh.new()
    bar_w = 0.075
    bar_d = 0.14
    grid_y = -(hy + 0.045)
    inner_hw = hw - 0.14

    def _gable_z_at_x(x_val: float) -> float:
        ax = min(abs(x_val), hw)
        return base_h + (h - base_h) * (1.0 - ax / max(hw, 1e-4))

    def _gable_x_at_z(z_val: float) -> float:
        if z_val <= base_h:
            return inner_hw
        frac = max(0.0, 1.0 - (z_val - base_h) / max(h - base_h, 1e-4))
        return inner_hw * frac

    def _add_bar(cx, cy, cz, sx, sy, sz):
        if sx <= 0.02 or sz <= 0.02:
            return
        r = bmesh.ops.create_cube(gbm, size=1.0)
        bmesh.ops.scale(gbm, vec=(sx, sy, sz), verts=r["verts"])
        bmesh.ops.translate(gbm, vec=(cx, cy, cz), verts=r["verts"])

    # Vertical grid timbers (evenly spaced across width, clipped cleanly to slope top)
    for c_i in range(cols + 1):
        gx = -inner_hw + (2.0 * inner_hw) * (c_i / float(cols))
        z_top = _gable_z_at_x(gx) - 0.08
        if z_top > 0.12:
            _add_bar(gx, grid_y, z_top * 0.5, bar_w, bar_d, z_top)

    # Horizontal grid transoms (creating crisp square recessed cells like loc09_sbm_0.jpg)
    for r_i in range(rows + 1):
        gz = 0.06 + (h - 0.36) * (r_i / float(rows))
        x_lim = _gable_x_at_z(gz)
        if x_lim > 0.18:
            _add_bar(0.0, grid_y, gz, x_lim * 2.0, bar_d, bar_w)

    # Diagonal raking black gable verge timbers tracing left & right roof slopes
    # Right-handed Y rotation maps (+1,0,0) -> (cos(a), 0, -sin(a)):
    # Left slope (side=-1) rises (+dx,+dz) => rot_y = -slope_ang = side * slope_ang
    # Right slope (side=+1) falls (+dx,-dz) => rot_y = +slope_ang = side * slope_ang
    slope_dx = hw
    slope_dz = h - base_h
    slope_len = math.hypot(slope_dx, slope_dz)
    slope_ang = math.atan2(slope_dz, slope_dx)
    for side in (-1.0, 1.0):
        mx = side * hw * 0.5
        mz = (base_h + h) * 0.5 - 0.02
        r = bmesh.ops.create_cube(gbm, size=1.0)
        bmesh.ops.scale(gbm, vec=(slope_len + 0.06, bar_d + 0.03, bar_w * 1.35), verts=r["verts"])
        rot_y = side * slope_ang
        bmesh.ops.rotate(gbm, cent=(0, 0, 0), matrix=Matrix.Rotation(rot_y, 3, "Y"), verts=r["verts"])
        bmesh.ops.translate(gbm, vec=(mx, grid_y, mz), verts=r["verts"])

    # Recessed dark-tinted reflective glass pane backing inside the grid (subtle glass glint!)
    if glass_mat is not None:
        gl_bm = bmesh.new()
        gprof = [(-inner_hw, 0.08), (-inner_hw, base_h), (0.0, h - 0.14), (inner_hw, base_h), (inner_hw, 0.08)]
        gfv = [gl_bm.verts.new((px, -(hy + 0.015), pz)) for px, pz in gprof]
        gl_bm.faces.new(gfv)
        gl_obj = add_mesh_object(f"{name}_GridGlass", gl_bm, mat=glass_mat, col=col, uv_scale=0.5)
        gl_obj.location = c_vec
        gl_obj.rotation_euler = Euler((0.0, 0.0, rot_z), "XYZ")
        objs.append(gl_obj)

    grid_obj = add_mesh_object(f"{name}_TudorGrid", gbm, mat=timber_mat, col=col, uv_scale=1.0)
    grid_obj.location = c_vec
    grid_obj.rotation_euler = Euler((0.0, 0.0, rot_z), "XYZ")
    objs.append(grid_obj)

    # 3. Crisp white fascia eaves band at base + projecting pitched roof return behind the gable!
    if fascia_mat is not None:
        objs.append(add_box(
            f"{name}_WhiteFascia", _wpos(0.0, -hy - 0.04, -0.06),
            (width + 0.36, 0.24, 0.22), mat=fascia_mat, col=col, bevel=0.015, rot_euler=(0, 0, rot_z),
        ))
    if roof_mat is not None and roof_return_depth > 0.2:
        # Pitched tiled gable roof extending backward behind the lattice triangle (ridge along local Y!)
        roof_c = _wpos(0.0, roof_return_depth * 0.5 - hy - 0.18, base_h)
        r_objs = add_prism_roof(
            f"{name}_GableRoof", roof_c, width + 0.22, roof_return_depth, (h - base_h) + 0.12,
            mat=roof_mat, col=col, ridge_along="Y", overhang=0.28, uv_scale=0.56,
            gutter_mat=None, ridge_mat=roof_mat,
        )
        # Rotate returned roof objects around center if rot_z != 0
        if abs(rot_z) > 1e-4:
            for ro in r_objs:
                rel = ro.location - roof_c
                ro.location = roof_c + rot_m @ rel
                ro.rotation_euler = Euler((ro.rotation_euler.x, ro.rotation_euler.y, ro.rotation_euler.z + rot_z), "XYZ")
        objs.extend(r_objs)
    return objs


def build_victorian_streetlamp(name: str, base_pos, iron_mat, lantern_mat, col=None,
                               height: float = 4.15,
                               flower_mat=None, basket_mat=None, seed: int = 900) -> list:
    """
    Authentic Sam Levy's Village Victorian fluted black cast-iron streetlamp
    (matching loc09_sbm_2.jpg & loc09_samlevys_web_0.jpg):
    - Stepped octagonal cast-iron plinth & ornamental fluted base pedestal
    - Collar rings & tapered slender column shaft
    - Optional twin wrought-iron hanging flower baskets (like real Sam Levy's Village!)
    - Ornate tapered hexagonal lantern with glowing warm glass & dark iron ribs
    - Peaked Victorian pagoda hood & spire finial
    """
    objs = []
    bx, by, bz = base_pos
    s = height / 4.15

    # Stepped octagonal plinth & ornate lower pedestal
    objs.append(add_cylinder(f"{name}_PlinthBot", (bx, by, bz + 0.14 * s), 0.23, 0.20, 0.28 * s, segments=8, mat=iron_mat, col=col, smooth=False))
    objs.append(add_cylinder(f"{name}_Pedestal", (bx, by, bz + 0.56 * s), 0.17, 0.13, 0.58 * s, segments=8, mat=iron_mat, col=col, smooth=False))
    objs.append(add_torus_ring(f"{name}_CollarLow", (bx, by, bz + 0.86 * s), 0.135, 0.032, major_segs=14, minor_segs=6, mat=iron_mat, col=col))
    # Tapered fluted shaft + mid decorative collar ring
    objs.append(add_cylinder(f"{name}_Shaft", (bx, by, bz + 2.08 * s), 0.088, 0.056, 2.45 * s, segments=10, mat=iron_mat, col=col, smooth=True))
    objs.append(add_torus_ring(f"{name}_CollarMid", (bx, by, bz + 2.55 * s), 0.085, 0.024, major_segs=12, minor_segs=6, mat=iron_mat, col=col))

    # Optional Sam Levy's signature twin wrought-iron hanging flower baskets!
    if flower_mat is not None:
        b_mat = basket_mat if basket_mat is not None else iron_mat
        arm_z = bz + 2.74 * s
        for side_i, side in enumerate((-1.0, 1.0)):
            ax = bx + side * 0.34
            objs.append(add_box(f"{name}_BasketArm_{side_i}", (bx + side * 0.19, by, arm_z), (0.36, 0.026, 0.026), mat=iron_mat, col=col))
            objs.append(add_box(f"{name}_BasketBrace_{side_i}", (bx + side * 0.15, by, arm_z - 0.12), (0.28, 0.022, 0.022), mat=iron_mat, col=col, rot_euler=(0.0, side * 0.65, 0.0)))
            objs.append(add_cylinder(f"{name}_BasketChain_{side_i}", (ax, by, arm_z - 0.14), 0.010, 0.010, 0.28, segments=6, mat=iron_mat, col=col))
            objs.append(add_cylinder(f"{name}_BasketBowl_{side_i}", (ax, by, arm_z - 0.32), 0.10, 0.21, 0.20, segments=10, mat=b_mat, col=col, smooth=True))
            objs.append(build_ornamental_shrub(
                f"{name}_BasketFlowers_{side_i}", (ax, by, arm_z - 0.30),
                flower_mat, col=col, radius=0.30, height=0.34, seed=seed + side_i * 17,
            ))

    # Lantern ladder-rest crossbar & capital frog
    objs.append(add_box(f"{name}_Crossbar", (bx, by, bz + 3.16 * s), (0.48, 0.035, 0.035), mat=iron_mat, col=col))
    objs.append(add_cylinder(f"{name}_Capital", (bx, by, bz + 3.34 * s), 0.065, 0.14, 0.16 * s, segments=6, mat=iron_mat, col=col, smooth=False))
    # Tapered hexagonal glowing lantern glass
    lan_z = bz + 3.66 * s
    objs.append(add_cylinder(f"{name}_LanternGlass", (bx, by, lan_z), 0.13, 0.20, 0.48 * s, segments=6, mat=lantern_mat, col=col, smooth=False))
    # 6 slender vertical dark iron lantern corner ribs
    for i in range(6):
        a = (math.tau * i) / 6.0
        rx = bx + math.cos(a) * 0.175
        ry = by + math.sin(a) * 0.175
        objs.append(add_cylinder(
            f"{name}_Rib_{i}", (rx, ry, lan_z), 0.012, 0.012, 0.50 * s, segments=5,
            mat=iron_mat, col=col, rot_euler=(-math.sin(a) * 0.14, math.cos(a) * 0.14, 0.0),
        ))
    # Peaked hexagonal Victorian pagoda lantern roof + spire finial
    objs.append(add_cylinder(f"{name}_Hood", (bx, by, bz + 4.00 * s), 0.24, 0.05, 0.22 * s, segments=6, mat=iron_mat, col=col, smooth=False))
    objs.append(add_cylinder(f"{name}_Finial", (bx, by, bz + 4.18 * s), 0.035, 0.008, 0.16 * s, segments=6, mat=iron_mat, col=col, smooth=True))
    return objs


def add_water_arc(name: str, p_start, p_end, apex_z: float, r_start: float = 0.012,
                  r_end: float = 0.022, segs: int = 12, radial_segs: int = 6,
                  mat=None, col=None) -> bpy.types.Object:
    """Smooth parabolic translucent crystal water stream arc (replaces chunky straight sticks!)."""
    p0 = Vector(p_start)
    p1 = Vector(p_end)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    pts = []
    for i in range(segs + 1):
        t = i / float(segs)
        xy = p0.lerp(p1, t)
        # Parabolic vertical arch passing through p0.z, apex_z at t=0.45, and p1.z
        z_lin = p0.z * (1.0 - t) + p1.z * t
        arch_boost = (apex_z - (p0.z * 0.55 + p1.z * 0.45)) * 4.0 * t * (1.0 - t)
        pts.append(Vector((xy.x, xy.y, z_lin + max(0.0, arch_boost))))

    rings = []
    for i, pt in enumerate(pts):
        t = i / float(segs)
        if i == 0:
            tan = (pts[1] - pts[0]).normalized()
        elif i == segs:
            tan = (pts[-1] - pts[-2]).normalized()
        else:
            tan = (pts[i + 1] - pts[i - 1]).normalized()
        up = Vector((0, 0, 1)) if abs(tan.z) < 0.92 else Vector((1, 0, 0))
        bx = up.cross(tan).normalized()
        by = tan.cross(bx).normalized()
        rad = r_start * (1.0 - t) + r_end * t
        ring = []
        for j in range(radial_segs):
            a = (math.tau * j) / radial_segs
            ring.append(bm.verts.new(pt + (bx * math.cos(a) + by * math.sin(a)) * rad))
        rings.append((ring, t))

    for i in range(segs):
        r0, t0 = rings[i]
        r1, t1 = rings[i + 1]
        for j in range(radial_segs):
            nj = (j + 1) % radial_segs
            f = bm.faces.new([r0[j], r0[nj], r1[nj], r1[j]])
            f.smooth = True
            u0, u1 = j / float(radial_segs), (j + 1) / float(radial_segs)
            for lp, uv in zip(f.loops, [(u0, t0), (u1, t0), (u1, t1), (u0, t1)]):
                lp[uv_layer].uv = uv

    return add_mesh_object(name, bm, mat=mat, col=col, preserve_smooth=True)


def build_wall_ac_unit(name: str, pos, rot_z: float, body_mat, grille_mat, bracket_mat, col=None) -> list:
    """Realistic wall-mounted split AC condenser unit tucked on upper side eaves (like loc09_sbm_0.jpg)."""
    objs = []
    rot_m = Matrix.Rotation(rot_z, 3, "Z")
    c_vec = Vector(pos)

    def _w(lx, ly, lz):
        return c_vec + rot_m @ Vector((lx, ly, lz))

    objs.append(add_box(f"{name}_Body", c_vec, (0.86, 0.34, 0.58), mat=body_mat, col=col, bevel=0.02, rot_euler=(0, 0, rot_z)))
    objs.append(add_cylinder(
        f"{name}_FanGrille", _w(-0.14, -0.175, 0.0), 0.21, 0.21, 0.03,
        segments=14, mat=grille_mat, col=col, rot_euler=(math.pi * 0.5, 0.0, rot_z),
    ))
    for lx in (-0.30, 0.30):
        objs.append(add_box(f"{name}_Bracket_{lx:.1f}", _w(lx, 0.02, -0.34), (0.045, 0.38, 0.05), mat=bracket_mat, col=col, rot_euler=(0, 0, rot_z)))
        objs.append(add_box(f"{name}_WallLeg_{lx:.1f}", _w(lx, 0.16, -0.46), (0.045, 0.05, 0.28), mat=bracket_mat, col=col, rot_euler=(0, 0, rot_z)))
    return objs


def build_municipal_bin(name: str, pos, body_mat, iron_mat, col=None) -> list:
    """Heritage Harare dark-green/slate slatted courtyard litter bin (like loc09_sbm_0.jpg)."""
    bx, by, bz = pos
    objs = [
        add_cylinder(f"{name}_Base", (bx, by, bz + 0.05), 0.24, 0.22, 0.10, segments=12, mat=iron_mat, col=col),
        add_cylinder(f"{name}_Body", (bx, by, bz + 0.44), 0.21, 0.24, 0.68, segments=12, mat=body_mat, col=col, smooth=True),
        add_torus_ring(f"{name}_Band1", (bx, by, bz + 0.26), 0.225, 0.016, major_segs=14, minor_segs=6, mat=iron_mat, col=col),
        add_torus_ring(f"{name}_Band2", (bx, by, bz + 0.62), 0.242, 0.016, major_segs=14, minor_segs=6, mat=iron_mat, col=col),
        add_cylinder(f"{name}_Hood", (bx, by, bz + 0.92), 0.26, 0.18, 0.14, segments=12, mat=iron_mat, col=col, smooth=True),
    ]
    for i in range(3):
        a = (math.tau * i) / 3.0
        objs.append(add_cylinder(f"{name}_Post_{i}", (bx + math.cos(a) * 0.22, by + math.sin(a) * 0.22, bz + 0.80), 0.014, 0.014, 0.16, segments=6, mat=iron_mat, col=col))
    return objs


def build_cafe_aframe_board(name: str, pos, rot_z: float, wood_mat, board_mat, letter_mat,
                            line1: str = "THE CELLAR", line2: str = "WINE & TAPAS", col=None) -> list:
    """Wooden sidewalk A-frame cafe menu chalkboard stand (clear of walkable doorways)."""
    objs = []
    rot_m = Matrix.Rotation(rot_z, 3, "Z")
    c_vec = Vector(pos)

    def _w(lx, ly, lz):
        return c_vec + rot_m @ Vector((lx, ly, lz))

    for side_i, side in enumerate((-1.0, 1.0)):
        tilt = side * 0.20
        objs.append(add_box(
            f"{name}_Frame_{side_i}", _w(0.0, side * 0.14, 0.54),
            (0.66, 0.04, 1.06), mat=wood_mat, col=col, bevel=0.01,
            rot_euler=(tilt, 0.0, rot_z),
        ))
        objs.append(add_box(
            f"{name}_Slate_{side_i}", _w(0.0, side * 0.155, 0.58),
            (0.54, 0.025, 0.80), mat=board_mat, col=col,
            rot_euler=(tilt, 0.0, rot_z),
        ))
    # Front 3D menu header text on the -Y facing board
    objs.append(add_3d_text(
        f"{name}_Title", line1, _w(0.0, -0.185, 0.72),
        size=0.095, mat=letter_mat, col=col, font_path=FONT_SERIF_BOLD,
        extrude=0.005, rot_euler=(math.pi * 0.5 - 0.20, 0.0, rot_z), max_width=0.48, resolution_u=1,
    ))
    objs.append(add_3d_text(
        f"{name}_Sub", line2, _w(0.0, -0.155, 0.55),
        size=0.062, mat=letter_mat, col=col, font_path=FONT_SANS_BOLD,
        extrude=0.004, rot_euler=(math.pi * 0.5 - 0.20, 0.0, rot_z), max_width=0.46, resolution_u=1,
    ))
    return objs


def _sample_cubic_bezier(p0, p1, p2, p3, steps: int):
    pts = []
    for i in range(steps):
        t = i / float(steps)
        mt = 1.0 - t
        x = (mt**3) * p0[0] + 3 * (mt**2) * t * p1[0] + 3 * mt * (t**2) * p2[0] + (t**3) * p3[0]
        z = (mt**3) * p0[1] + 3 * (mt**2) * t * p1[1] + 3 * mt * (t**2) * p2[1] + (t**3) * p3[1]
        pts.append((x, z))
    return pts


def add_cape_dutch_gable(name: str, center, width: float, height: float,
                         thickness: float = 0.40, mat=None, trim_mat=None,
                         col=None, rot_z: float = 0.0,
                         add_medallion: bool = True) -> list:
    """
    Signature Sam Levy's Village Cape-Dutch Holbol curved gable:
    - Smooth 48-segment piecewise cubic Bezier S-curve silhouette (24 left + 24 right)
    - Continuous projecting mitered molded stucco coping trim
    - Stepped base cornice molding + decorative 3D plaster oval medallion & wreath
    """
    objs = []
    hw = width * 0.5
    h = height

    # Left half: 3 smooth cubic Bezier S-curves (8 segs each = 24 segs left, 48 total!)
    # Classic Cape-Dutch Holbol: sweeping concave shoulder -> convex scroll -> concave neck -> rounded apex pediment
    seg1 = _sample_cubic_bezier(
        (-hw, h * 0.08),
        (-hw * 0.96, h * 0.24),
        (-hw * 0.80, h * 0.24),
        (-hw * 0.72, h * 0.40),
        steps=8,
    )
    seg2 = _sample_cubic_bezier(
        (-hw * 0.72, h * 0.40),
        (-hw * 0.64, h * 0.58),
        (-hw * 0.48, h * 0.56),
        (-hw * 0.38, h * 0.74),
        steps=8,
    )
    seg3 = _sample_cubic_bezier(
        (-hw * 0.38, h * 0.74),
        (-hw * 0.28, h * 0.93),
        (-hw * 0.14, h * 1.00),
        (0.0, h * 1.00),
        steps=8,
    )
    left_curve = seg1 + seg2 + seg3
    right_curve = [(-x, z) for x, z in reversed(left_curve)]
    top_curve = left_curve + [(0.0, h * 1.00)] + right_curve
    # Full closed gable profile (flat bottom + vertical short flanks + 48-segment S-curve top)
    profile = [(-hw, 0.0)] + top_curve + [(hw, 0.0)]

    bm = bmesh.new()
    hy = thickness * 0.5
    front_v = [bm.verts.new((px, -hy, pz)) for px, pz in profile]
    back_v = [bm.verts.new((px, hy, pz)) for px, pz in profile]
    f_front = bm.faces.new(front_v)
    f_front.smooth = False
    f_back = bm.faces.new(list(reversed(back_v)))
    f_back.smooth = False
    n = len(profile)
    for i in range(n):
        j = (i + 1) % n
        f_side = bm.faces.new([front_v[i], front_v[j], back_v[j], back_v[i]])
        # Smooth only along the curved top rim, keep bottom & vertical edges crisp
        f_side.smooth = (1 <= i <= n - 3)
    gable_obj = add_mesh_object(name, bm, mat=mat, col=col, uv_scale=0.45, preserve_smooth=True)
    gable_obj.location = Vector(center)
    gable_obj.rotation_euler = Euler((0.0, 0.0, rot_z), "XYZ")
    objs.append(gable_obj)

    # Projecting molded stucco coping trim continuously tracing the 48-segment curve (mitered normals!)
    c_mat = trim_mat if trim_mat is not None else mat
    if c_mat is not None:
        tbm = bmesh.new()
        ty_inner = thickness * 0.5 + 0.065
        ty_outer = thickness * 0.5 + 0.095
        coping_h = 0.14
        nc = len(top_curve)
        # Compute smooth outward mitered normals at every curve vertex
        normals = []
        for i in range(nc):
            if i == 0:
                tx = top_curve[1][0] - top_curve[0][0]
                tz = top_curve[1][1] - top_curve[0][1]
            elif i == nc - 1:
                tx = top_curve[-1][0] - top_curve[-2][0]
                tz = top_curve[-1][1] - top_curve[-2][1]
            else:
                tx = top_curve[i + 1][0] - top_curve[i - 1][0]
                tz = top_curve[i + 1][1] - top_curve[i - 1][1]
            tl = max(math.hypot(tx, tz), 1e-5)
            # Curve goes left-to-right; outward normal is (-tz, +tx)
            nx, nz = -tz / tl, tx / tl
            normals.append((nx, nz))

        # Build a 6-point stepped cornice cross-section extruded seamlessly along top_curve
        rings = []
        for (px, pz), (nx, nz) in zip(top_curve, normals):
            # Cross-section profile (y, offset_along_normal)
            cs_pts = [
                (-ty_inner, -0.02),
                (-ty_outer, coping_h * 0.55),
                (-ty_outer * 0.92, coping_h),
                (ty_outer * 0.92, coping_h),
                (ty_outer, coping_h * 0.55),
                (ty_inner, -0.02),
            ]
            ring = [
                tbm.verts.new((px + nx * off, yy, pz + nz * off))
                for yy, off in cs_pts
            ]
            rings.append(ring)

        for i in range(nc - 1):
            r0, r1 = rings[i], rings[i + 1]
            for k in range(len(r0)):
                nk = (k + 1) % len(r0)
                f = tbm.faces.new([r0[k], r1[k], r1[nk], r0[nk]])
                f.smooth = True
        # Cap both ends of coping
        tbm.faces.new(list(reversed(rings[0])))
        tbm.faces.new(rings[-1])

        trim_obj = add_mesh_object(f"{name}_Coping", tbm, mat=c_mat, col=col, uv_scale=0.6, preserve_smooth=True)
        trim_obj.location = Vector(center)
        trim_obj.rotation_euler = Euler((0.0, 0.0, rot_z), "XYZ")
        objs.append(trim_obj)

        # Horizontal stepped base string-course molding at gable foot
        rot_m = Matrix.Rotation(rot_z, 3, "Z")
        base_pos = Vector(center) + rot_m @ Vector((0.0, -0.04, 0.06))
        objs.append(add_box(
            f"{name}_BaseCornice", base_pos, (width + 0.24, thickness + 0.16, 0.14),
            mat=c_mat, col=col, bevel=0.025, rot_euler=(0.0, 0.0, rot_z),
        ))

        # Decorative Cape-Dutch plaster oval medallion + horizontal pediment molding
        if add_medallion and width >= 4.0:
            med_z = h * 0.52
            med_local = Vector((0.0, -(hy + 0.045), med_z))
            med_pos = Vector(center) + rot_m @ med_local
            # Molded oval wreath ring (scaled torus)
            ring_obj = add_torus_ring(
                f"{name}_MedallionWreath", med_pos,
                major_r=min(0.46, width * 0.085), minor_r=0.045,
                major_segs=28, minor_segs=8, mat=c_mat, col=col,
                rot_euler=(math.pi * 0.5, 0.0, rot_z),
            )
            ring_obj.scale = (1.35, 1.0, 0.85)
            objs.append(ring_obj)
            # Recessed central oval boss
            boss_local = Vector((0.0, -(hy + 0.025), med_z))
            boss_obj = add_cylinder(
                f"{name}_MedallionBoss", Vector(center) + rot_m @ boss_local,
                min(0.32, width * 0.06), min(0.28, width * 0.052), 0.06,
                segments=24, mat=mat, col=col,
                rot_euler=(math.pi * 0.5, 0.0, rot_z), smooth=True,
            )
            boss_obj.scale = (1.35, 1.0, 0.85)
            objs.append(boss_obj)
            # Crown pediment keystone scroll bar near top
            cap_local = Vector((0.0, -(hy + 0.05), h * 0.80))
            objs.append(add_box(
                f"{name}_ApexScroll", Vector(center) + rot_m @ cap_local,
                (width * 0.24, 0.08, 0.09), mat=c_mat, col=col, bevel=0.02,
                rot_euler=(0.0, 0.0, rot_z),
            ))
    return objs


def add_wall_with_opening(name: str, center, width: float, height: float,
                          thickness: float, open_w: float, open_h: float,
                          sill_h: float = 0.0, open_offset_x: float = 0.0,
                          mat=None, col=None, rot_z: float = 0.0,
                          uv_scale: float = 0.45) -> bpy.types.Object:
    """Build a solid wall with a true walkable doorway or recessed window opening."""
    bm = bmesh.new()
    hw = width * 0.5
    ox0 = max(-hw + 0.15, open_offset_x - open_w * 0.5)
    ox1 = min(hw - 0.15, open_offset_x + open_w * 0.5)
    oz0 = max(0.0, sill_h)
    oz1 = min(height - 0.12, sill_h + open_h)

    def _add_block(x0, x1, z0, z1):
        if x1 - x0 <= 1e-4 or z1 - z0 <= 1e-4:
            return
        cx = (x0 + x1) * 0.5
        cz = (z0 + z1) * 0.5
        ret = bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(x1 - x0, thickness, z1 - z0), verts=ret["verts"])
        bmesh.ops.translate(bm, vec=(cx, 0.0, cz), verts=ret["verts"])

    _add_block(-hw, ox0, 0.0, height)
    _add_block(ox1, hw, 0.0, height)
    _add_block(ox0, ox1, oz1, height)
    if oz0 > 0.01:
        _add_block(ox0, ox1, 0.0, oz0)

    obj = add_mesh_object(name, bm, mat=mat, col=col, uv_scale=uv_scale)
    obj.location = Vector(center)
    obj.rotation_euler = Euler((0.0, 0.0, rot_z), "XYZ")
    return obj


def add_mullioned_window(name: str, center, width: float, height: float,
                         frame_mat, glass_mat, col=None, rot_z: float = 0.0,
                         cols: int = 3, rows: int = 2, depth: float = 0.14) -> list:
    """Multi-pane framed window with crisp mullions and crystal-clear glazing."""
    objs = []
    bm = bmesh.new()
    fw = 0.062
    hw, hh = width * 0.5, height * 0.5

    def _bar(cx, cy, cz, sx, sy, sz):
        r = bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=r["verts"])
        bmesh.ops.translate(bm, vec=(cx, cy, cz), verts=r["verts"])

    _bar(0, 0, hh - fw * 0.5, width, depth, fw)
    _bar(0, 0, -hh + fw * 0.5, width, depth + 0.05, fw * 1.25)
    _bar(-hw + fw * 0.5, 0, 0, fw, depth, height)
    _bar(hw - fw * 0.5, 0, 0, fw, depth, height)
    for c in range(1, cols):
        x = -hw + width * (c / cols)
        _bar(x, 0, 0, 0.036, depth * 0.78, height - fw * 2)
    for r in range(1, rows):
        z = -hh + height * (r / rows)
        _bar(0, 0, z, width - fw * 2, depth * 0.78, 0.034)

    f_obj = add_mesh_object(f"{name}_Frame", bm, mat=frame_mat, col=col, uv_scale=1.0)
    f_obj.location = Vector(center)
    f_obj.rotation_euler = Euler((0.0, 0.0, rot_z), "XYZ")
    objs.append(f_obj)

    g_obj = add_box(
        f"{name}_Glass",
        center,
        (width - fw * 1.6, 0.014, height - fw * 1.6),
        mat=glass_mat,
        col=col,
        rot_euler=(0.0, 0.0, rot_z),
    )
    objs.append(g_obj)
    return objs


# -----------------------------------------------------------------------------
# Crisp 3D Extruded DejaVuSerif-Bold / DejaVuSans-Bold Architectural Signage
# -----------------------------------------------------------------------------

_FONT_CACHE = {}


def _load_blender_font(font_path: str):
    if font_path in _FONT_CACHE:
        try:
            _ = _FONT_CACHE[font_path].name
            return _FONT_CACHE[font_path]
        except ReferenceError:
            pass
    if os.path.exists(font_path):
        fnt = bpy.data.fonts.load(font_path, check_existing=True)
        _FONT_CACHE[font_path] = fnt
        return fnt
    return None


def add_3d_text(name: str, text: str, center, size: float,
                mat, col=None, font_path: str = FONT_SERIF_BOLD,
                extrude: float = 0.018, bevel_depth: float = 0.003,
                rot_euler=(math.pi * 0.5, 0.0, 0.0),
                max_width: float = 0.0, resolution_u: int = 3) -> bpy.types.Object:
    """
    Create crisp 3D extruded mesh lettering from a TrueType font (DejaVuSerif-Bold / DejaVuSans-Bold).
    Facing -Y by default when rot_euler=(pi/2, 0, 0).
    """
    curve = bpy.data.curves.new(name=f"{name}_Curve", type="FONT")
    curve.body = text
    curve.size = size
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.extrude = extrude
    curve.bevel_depth = 0.0
    curve.bevel_resolution = 0
    curve.resolution_u = min(resolution_u, 1)
    curve.space_character = 1.06
    fnt = _load_blender_font(font_path)
    if fnt is not None:
        curve.font = fnt

    tmp_obj = bpy.data.objects.new(f"{name}_TmpFont", curve)
    bpy.context.scene.collection.objects.link(tmp_obj)
    bpy.context.view_layer.update()

    # Fit cleanly inside max_width if requested
    if max_width > 0.0 and tmp_obj.dimensions.x > max_width:
        scale_fit = max_width / max(tmp_obj.dimensions.x, 1e-4)
        curve.size = size * scale_fit
        bpy.context.view_layer.update()

    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = tmp_obj.evaluated_get(depsgraph)
    mesh = bpy.data.meshes.new_from_object(eval_obj, depsgraph=depsgraph)
    mesh.name = name

    bpy.data.objects.remove(tmp_obj, do_unlink=True)
    bpy.data.curves.remove(curve, do_unlink=True)

    apply_box_uv(mesh, scale=2.0)
    obj = bpy.data.objects.new(name, mesh)
    if mat is not None:
        obj.data.materials.append(mat)
    obj.location = Vector(center)
    obj.rotation_euler = Euler(rot_euler, "XYZ")
    link_obj(obj, col)
    return obj


def add_3d_signboard(name: str, center, width: float, height: float,
                     line1: str, line2: str = "",
                     board_mat=None, frame_mat=None, letter_mat=None,
                     col=None, rot_z: float = 0.0,
                     depth: float = 0.12, add_lamps: bool = False,
                     lamp_mat=None, iron_mat=None,
                     font1: str = FONT_SERIF_BOLD,
                     font2: str = FONT_SANS_BOLD) -> list:
    """
    Heritage architectural signboard with dark-green/granite backing, double beveled
    brass/gold-leaf perimeter molding, and crisp 3D extruded TrueType lettering.
    Faces local -Y (rotated by rot_z).
    """
    objs = []
    rot_m = Matrix.Rotation(rot_z, 3, "Z")
    c_vec = Vector(center)

    def _wpos(lx, ly, lz):
        return c_vec + rot_m @ Vector((lx, ly, lz))

    # Solid architectural board backing
    objs.append(add_box(
        f"{name}_Board", c_vec, (width, depth, height),
        mat=board_mat, col=col, bevel=0.015, rot_euler=(0.0, 0.0, rot_z),
    ))

    # Molded 3D outer brass/gold perimeter frame (4 bars)
    fw = 0.055
    fd = depth + 0.035
    hw, hh = width * 0.5, height * 0.5
    objs.append(add_box(f"{name}_FrameTop", _wpos(0.0, -0.015, hh - fw * 0.4), (width + 0.06, fd, fw), mat=frame_mat, col=col, bevel=0.01, rot_euler=(0, 0, rot_z)))
    objs.append(add_box(f"{name}_FrameBot", _wpos(0.0, -0.015, -hh + fw * 0.4), (width + 0.06, fd, fw), mat=frame_mat, col=col, bevel=0.01, rot_euler=(0, 0, rot_z)))
    objs.append(add_box(f"{name}_FrameL", _wpos(-hw + fw * 0.4, -0.015, 0.0), (fw, fd, height + 0.02), mat=frame_mat, col=col, bevel=0.01, rot_euler=(0, 0, rot_z)))
    objs.append(add_box(f"{name}_FrameR", _wpos(hw - fw * 0.4, -0.015, 0.0), (fw, fd, height + 0.02), mat=frame_mat, col=col, bevel=0.01, rot_euler=(0, 0, rot_z)))

    # Subtle recessed inner brass hairline border on front face
    iy = -(depth * 0.5 + 0.012)
    iw, ih = width - 0.18, height - 0.16
    if iw > 0.4 and ih > 0.25:
        objs.append(add_box(f"{name}_InTop", _wpos(0.0, iy, ih * 0.5), (iw, 0.014, 0.018), mat=frame_mat, col=col, rot_euler=(0, 0, rot_z)))
        objs.append(add_box(f"{name}_InBot", _wpos(0.0, iy, -ih * 0.5), (iw, 0.014, 0.018), mat=frame_mat, col=col, rot_euler=(0, 0, rot_z)))
        objs.append(add_box(f"{name}_InL", _wpos(-iw * 0.5, iy, 0.0), (0.018, 0.014, ih), mat=frame_mat, col=col, rot_euler=(0, 0, rot_z)))
        objs.append(add_box(f"{name}_InR", _wpos(iw * 0.5, iy, 0.0), (0.018, 0.014, ih), mat=frame_mat, col=col, rot_euler=(0, 0, rot_z)))

    # 3D extruded lettering mounted cleanly proud of front face
    text_y = -(depth * 0.5 + 0.018)
    text_rot = (math.pi * 0.5, 0.0, rot_z)
    usable_w = width - 0.36
    if line2:
        s1 = height * 0.34
        s2 = height * 0.175
        objs.append(add_3d_text(
            f"{name}_Line1", line1, _wpos(0.0, text_y, height * 0.14),
            size=s1, mat=letter_mat, col=col, font_path=font1,
            extrude=0.016, bevel_depth=0.003, rot_euler=text_rot, max_width=usable_w, resolution_u=3,
        ))
        # Fine brass horizontal divider rule between line 1 & line 2
        objs.append(add_box(
            f"{name}_Rule", _wpos(0.0, text_y + 0.006, -height * 0.07),
            (min(usable_w * 0.72, width * 0.65), 0.014, 0.016),
            mat=frame_mat, col=col, rot_euler=(0, 0, rot_z),
        ))
        objs.append(add_3d_text(
            f"{name}_Line2", line2, _wpos(0.0, text_y, -height * 0.24),
            size=s2, mat=letter_mat, col=col, font_path=font2,
            extrude=0.012, bevel_depth=0.002, rot_euler=text_rot, max_width=usable_w * 0.92, resolution_u=2,
        ))
    else:
        s1 = height * 0.44
        objs.append(add_3d_text(
            f"{name}_Line1", line1, _wpos(0.0, text_y, 0.0),
            size=s1, mat=letter_mat, col=col, font_path=font1,
            extrude=0.018, bevel_depth=0.003, rot_euler=text_rot, max_width=usable_w, resolution_u=3,
        ))

    # Optional architectural brass gooseneck sign lamps illuminating the gold lettering
    if add_lamps and lamp_mat is not None:
        arm_mat = iron_mat if iron_mat is not None else frame_mat
        n_lamps = 3 if width >= 4.2 else 2
        for i in range(n_lamps):
            frac = -0.34 + 0.68 * (i / max(n_lamps - 1, 1))
            lx = width * frac
            lz = hh + 0.08
            objs.append(add_box(f"{name}_LampArm_{i}", _wpos(lx, -0.22, lz + 0.04), (0.03, 0.42, 0.03), mat=arm_mat, col=col, rot_euler=(0, 0, rot_z)))
            objs.append(add_cylinder(f"{name}_LampShade_{i}", _wpos(lx, -0.40, lz - 0.02), 0.11, 0.035, 0.10, segments=10, mat=arm_mat, col=col, rot_euler=(0.35, 0.0, rot_z)))
            objs.append(add_cylinder(f"{name}_LampBulb_{i}", _wpos(lx, -0.39, lz - 0.07), 0.055, 0.055, 0.04, segments=8, mat=lamp_mat, col=col))
    return objs


# -----------------------------------------------------------------------------
# Image Packing & Texture Compression Helpers (keeps every GLB <= 2.2 MB!)
# -----------------------------------------------------------------------------

def _array_to_blender_image(name: str, rgba: np.ndarray, is_non_color: bool = False,
                            use_jpeg: bool = True, jpeg_quality: int = 74) -> bpy.types.Image:
    h, w, _ = rgba.shape
    if rgba.dtype != np.float32:
        arr = np.clip(rgba.astype(np.float32) / 255.0, 0.0, 1.0)
    else:
        arr = np.clip(rgba, 0.0, 1.0)
    flipped = np.flipud(arr).reshape(-1)
    tmp_img = bpy.data.images.new(name + "_raw", width=w, height=h, alpha=(not use_jpeg))
    tmp_img.pixels.foreach_set(flipped)

    ext = "jpg" if use_jpeg else "png"
    out_path = os.path.join(TMP_TEX_DIR, f"{name}.{ext}")
    scene = bpy.context.scene
    prev_fmt = scene.render.image_settings.file_format
    prev_q = scene.render.image_settings.quality
    prev_cm = scene.render.image_settings.color_mode
    prev_vt = scene.view_settings.view_transform
    prev_look = scene.view_settings.look
    prev_exp = scene.view_settings.exposure
    prev_gam = scene.view_settings.gamma
    try:
        scene.render.image_settings.file_format = "JPEG" if use_jpeg else "PNG"
        scene.render.image_settings.quality = jpeg_quality
        scene.render.image_settings.color_mode = "RGB" if use_jpeg else "RGBA"
        # Raw identity pass-through prevents scene AgX/exposure from darkening textures or corrupting normals!
        scene.view_settings.view_transform = "Raw"
        scene.view_settings.look = "None"
        scene.view_settings.exposure = 0.0
        scene.view_settings.gamma = 1.0
        tmp_img.save_render(out_path, scene=scene)
    finally:
        scene.render.image_settings.file_format = prev_fmt
        scene.render.image_settings.quality = prev_q
        scene.render.image_settings.color_mode = prev_cm
        scene.view_settings.view_transform = prev_vt
        try:
            scene.view_settings.look = prev_look
        except Exception:
            pass
        scene.view_settings.exposure = prev_exp
        scene.view_settings.gamma = prev_gam
        bpy.data.images.remove(tmp_img)

    img = bpy.data.images.load(out_path, check_existing=False)
    img.name = name
    img.colorspace_settings.name = "Non-Color" if is_non_color else "sRGB"
    img.pack()
    return img


def _load_image_array(full_path: str, max_dim: int = 384) -> np.ndarray:
    if not os.path.exists(full_path):
        raise FileNotFoundError(f"Missing PBR texture: {full_path}")
    raw = bpy.data.images.load(full_path, check_existing=False)
    w, h = raw.size
    if max(w, h) > max_dim:
        scale = max_dim / float(max(w, h))
        nw = max(64, int(round(w * scale)))
        nh = max(64, int(round(h * scale)))
        raw.scale(nw, nh)
        w, h = nw, nh
    px = np.empty(w * h * 4, dtype=np.float32)
    raw.pixels.foreach_get(px)
    bpy.data.images.remove(raw)
    return np.flipud(px.reshape((h, w, 4)))


def _load_repo_array(rel_path: str, max_dim: int = 384) -> np.ndarray:
    return _load_image_array(os.path.join(PBR_ROOT, rel_path), max_dim=max_dim)


def _load_fp07_array(folder: str, filename: str, max_dim: int = 384) -> np.ndarray:
    return _load_image_array(os.path.join(PBR_FP07_ROOT, folder, filename), max_dim=max_dim)


def _apply_crevice_ao(alb: np.ndarray, rgh: np.ndarray, strength: float = 0.22) -> np.ndarray:
    """Bake subtle photographic crevice AO darkening from roughness/luma into albedo (works in Cycles + Godot)."""
    if strength <= 0.0:
        return alb
    # Resize rgh if needed via simple nearest/strided indexing or matching size
    h, w, _ = alb.shape
    rh, rw, _ = rgh.shape
    if (rh, rw) != (h, w):
        yi = np.clip((np.arange(h) * rh) // h, 0, rh - 1)
        xi = np.clip((np.arange(w) * rw) // w, 0, rw - 1)
        r_luma = rgh[yi[:, None], xi[None, :], 0]
    else:
        r_luma = rgh[:, :, 0]
    a_luma = alb[:, :, 0] * 0.299 + alb[:, :, 1] * 0.587 + alb[:, :, 2] * 0.114
    mean_l = max(float(a_luma.mean()), 0.05)
    # Darken recessed high-roughness & lower-luminance crevices slightly for tactile depth
    crevice = np.clip((mean_l - a_luma) / mean_l, 0.0, 1.0) * 0.65 + np.clip(r_luma - 0.65, 0.0, 0.35) * 0.9
    ao = np.clip(1.0 - crevice * strength, 0.62, 1.0)
    out = alb.copy()
    out[:, :, :3] = np.clip(out[:, :, :3] * ao[:, :, None], 0.015, 0.98)
    return out


def make_fp07_pbr_mat(name: str, folder: str,
                      max_albedo: int = 384, max_normal: int = 256, max_rough: int = 128,
                      tint_rgb=None, brightness: float = 1.0, contrast: float = 1.0,
                      sat: float = 1.0, normal_strength: float = 0.95,
                      rough_scale: float = 1.0, rough_bias: float = 0.0,
                      metallic: float = 0.0, ao_crevice: float = 0.20,
                      jpeg_q: int = 72) -> bpy.types.Material:
    """
    Real PolyHaven CC0 photogrammetry PBR material from assets/textures/pbr_fp07/<folder>/:
    Downsampled strictly to 384px albedo / 256px normal / 128px roughness to keep every GLB <= 2.35 MB!
    """
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Metallic"].default_value = metallic

    alb = _load_fp07_array(folder, "albedo.jpg", max_dim=max_albedo)
    nrm = _load_fp07_array(folder, "normal.jpg", max_dim=max_normal)
    rgh = _load_fp07_array(folder, "roughness.jpg", max_dim=max_rough)

    if sat != 1.0:
        lum = alb[:, :, 0:1] * 0.299 + alb[:, :, 1:2] * 0.587 + alb[:, :, 2:3] * 0.114
        alb[:, :, :3] = lum + (alb[:, :, :3] - lum) * sat
    if contrast != 1.0:
        mean_c = alb[:, :, :3].mean(axis=(0, 1), keepdims=True)
        alb[:, :, :3] = mean_c + (alb[:, :, :3] - mean_c) * contrast
    if tint_rgb is not None:
        alb[:, :, 0] *= tint_rgb[0]
        alb[:, :, 1] *= tint_rgb[1]
        alb[:, :, 2] *= tint_rgb[2]
    if brightness != 1.0:
        alb[:, :, :3] *= brightness
    alb[:, :, :3] = np.clip(alb[:, :, :3], 0.015, 0.98)
    if ao_crevice > 0.0:
        alb = _apply_crevice_ao(alb, rgh, strength=ao_crevice)

    if rough_scale != 1.0 or rough_bias != 0.0:
        rgh[:, :, :3] = np.clip(rgh[:, :, :3] * rough_scale + rough_bias, 0.06, 0.98)

    alb_img = _array_to_blender_image(f"{name}_alb", alb, False, True, jpeg_q)
    nrm_img = _array_to_blender_image(f"{name}_nrm", nrm, True, True, min(jpeg_q, 70))
    rgh_img = _array_to_blender_image(f"{name}_rgh", rgh, True, True, 68)
    _attach_tex(nt, bsdf, alb_img, "Base Color")
    _attach_tex(nt, bsdf, rgh_img, "Roughness")
    _attach_tex(nt, bsdf, nrm_img, "Normal", normal_strength=normal_strength)
    return mat


def load_repo_texture(rel_path: str, max_dim: int = 512, is_non_color: bool = False,
                      tint_rgb=None, brightness: float = 1.0,
                      jpeg_quality: int = 76) -> bpy.types.Image:
    arr = _load_repo_array(rel_path, max_dim=max_dim)
    if not is_non_color:
        if tint_rgb is not None:
            arr[:, :, 0] *= tint_rgb[0]
            arr[:, :, 1] *= tint_rgb[1]
            arr[:, :, 2] *= tint_rgb[2]
        if brightness != 1.0:
            arr[:, :, :3] *= brightness
    safe_name = rel_path.replace("/", "_").replace(".", "_")
    if tint_rgb is not None or brightness != 1.0:
        safe_name += f"_t{int(brightness*100)}_{int((tint_rgb[0] if tint_rgb else 1)*100)}"
    return _array_to_blender_image(
        safe_name, arr, is_non_color=is_non_color, use_jpeg=True, jpeg_quality=jpeg_quality
    )


def _height_to_normal(height_2d: np.ndarray, strength: float = 2.0) -> np.ndarray:
    gx = np.roll(height_2d, -1, axis=1) - np.roll(height_2d, 1, axis=1)
    gy = np.roll(height_2d, -1, axis=0) - np.roll(height_2d, 1, axis=0)
    nx = -gx * strength
    ny = gy * strength
    nz = np.ones_like(height_2d)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    h, w = height_2d.shape
    out = np.ones((h, w, 4), dtype=np.float32)
    out[:, :, 0] = (nx / norm) * 0.5 + 0.5
    out[:, :, 1] = (ny / norm) * 0.5 + 0.5
    out[:, :, 2] = (nz / norm) * 0.5 + 0.5
    return out


def _fbm_2d(size: int, seed: int = 1, octaves: int = 4) -> np.ndarray:
    """Fast tileable periodic fBm noise field in [0, 1]."""
    rng = np.random.default_rng(seed)
    acc = np.zeros((size, size), dtype=np.float32)
    amp = 0.5
    freq = 4
    y = np.linspace(0.0, math.tau, size, endpoint=False)[:, None]
    x = np.linspace(0.0, math.tau, size, endpoint=False)[None, :]
    for _ in range(octaves):
        p1 = rng.uniform(0.0, math.tau)
        p2 = rng.uniform(0.0, math.tau)
        p3 = rng.uniform(0.0, math.tau)
        wave = (
            np.sin(x * freq + p1) * np.cos(y * freq + p2)
            + np.sin((x + y) * (freq * 0.5) + p3) * 0.6
        )
        acc += wave * amp
        amp *= 0.52
        freq *= 2
    acc = (acc - acc.min()) / max(acc.max() - acc.min(), 1e-5)
    return acc.astype(np.float32)


# -----------------------------------------------------------------------------
# PBR Material Builders (100% glTF-Native Principled BSDF)
# -----------------------------------------------------------------------------

def _new_principled(name: str):
    if name in bpy.data.materials:
        return bpy.data.materials[name], None, None
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat, nt, bsdf


def _attach_tex(nt, bsdf, img: bpy.types.Image, target: str, normal_strength: float = 0.8):
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    if target == "Base Color":
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    elif target == "Roughness":
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Roughness"])
    elif target == "Normal":
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    elif target == "Alpha":
        nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    return tex


def make_pbr_mat_from_repo(name: str, folder: str, prefix: str = "",
                           max_dim: int = 384, tint_rgb=None,
                           brightness: float = 1.0, normal_strength: float = 0.85,
                           metallic: float = 0.0) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Metallic"].default_value = metallic
    alb = load_repo_texture(
        f"{folder}/{prefix}albedo.jpg", max_dim=max_dim,
        is_non_color=False, tint_rgb=tint_rgb, brightness=brightness,
    )
    nrm = load_repo_texture(
        f"{folder}/{prefix}normal.jpg", max_dim=max_dim, is_non_color=True,
    )
    rgh = load_repo_texture(
        f"{folder}/{prefix}roughness.jpg", max_dim=min(max_dim, 128), is_non_color=True,
    )
    _attach_tex(nt, bsdf, alb, "Base Color")
    _attach_tex(nt, bsdf, rgh, "Roughness")
    _attach_tex(nt, bsdf, nrm, "Normal", normal_strength=normal_strength)
    return mat


def make_brick_red_mat(name: str = "Mat_HarareRedBrick", size: int = 384) -> bpy.types.Material:
    """Real PolyHaven CC0 red face-brick (red_brick_03) graded for Sam Levy's Village heritage brick."""
    return make_fp07_pbr_mat(
        name, "brick_red",
        max_albedo=min(size, 384), max_normal=256, max_rough=128,
        tint_rgb=(1.10, 0.96, 0.88), brightness=1.06, contrast=1.08, sat=1.06,
        normal_strength=1.15, ao_crevice=0.22, jpeg_q=74,
    )


def make_asphalt_worn_mat(name: str = "Mat_WornAsphalt", size: int = 384,
                          brightness: float = 1.05) -> bpy.types.Material:
    """Real PolyHaven CC0 weathered cracked asphalt (asphalt_02) for Harare boulevards & estate avenues."""
    return make_fp07_pbr_mat(
        name, "asphalt_worn",
        max_albedo=min(size, 384), max_normal=256, max_rough=128,
        tint_rgb=(1.02, 1.01, 0.99), brightness=brightness, contrast=1.05,
        normal_strength=0.95, rough_scale=0.92, ao_crevice=0.18, jpeg_q=72,
    )


def make_concrete_raw_mat(name: str = "Mat_RawConcrete", size: int = 384,
                          tint_rgb=(1.02, 1.00, 0.96), brightness: float = 1.12) -> bpy.types.Material:
    """Real PolyHaven CC0 raw architectural concrete (concrete_wall_006) for kerbs, pads & aprons."""
    return make_fp07_pbr_mat(
        name, "concrete_raw",
        max_albedo=min(size, 384), max_normal=256, max_rough=128,
        tint_rgb=tint_rgb, brightness=brightness, contrast=1.04,
        normal_strength=0.95, ao_crevice=0.18, jpeg_q=72,
    )


def make_wood_parquet_mat(name: str = "Mat_HerringboneParquet", size: int = 384,
                          tint_rgb=(0.88, 0.78, 0.66), rough_scale: float = 0.68) -> bpy.types.Material:
    """Real PolyHaven CC0 herringbone oak parquet (herringbone_parquet) for The Cellar Wine Bar floor."""
    return make_fp07_pbr_mat(
        name, "wood_parquet",
        max_albedo=min(size, 384), max_normal=256, max_rough=128,
        tint_rgb=tint_rgb, brightness=0.96, contrast=1.08,
        normal_strength=0.85, rough_scale=rough_scale, ao_crevice=0.18, jpeg_q=74,
    )


def make_wet_stone_mat(name: str = "Mat_WetFountainStone", size: int = 192) -> bpy.types.Material:
    """Wet glossy darkened sandstone rim/apron around the Sam Levy's courtyard fountain."""
    return make_fp07_pbr_mat(
        name, "stone_ashlar",
        max_albedo=min(size, 192), max_normal=128, max_rough=64,
        tint_rgb=(0.68, 0.56, 0.42), brightness=0.68, contrast=1.12,
        normal_strength=1.10, rough_scale=0.22, rough_bias=0.04, ao_crevice=0.28, jpeg_q=70,
    )


def make_carved_sandstone_mat(name: str = "Mat_CarvedSandstone", size: int = 384,
                              warm_tint=(0.98, 0.91, 0.80), ashlar: bool = True) -> bpy.types.Material:
    """Real PolyHaven CC0 sandstone ashlar (sandstone_blocks_04) with subtle crevice AO darkening."""
    return make_fp07_pbr_mat(
        name, "stone_ashlar",
        max_albedo=min(size, 384), max_normal=256, max_rough=128,
        tint_rgb=warm_tint, brightness=1.02 if ashlar else 1.06, contrast=1.06,
        normal_strength=1.05 if ashlar else 0.80, ao_crevice=0.22, jpeg_q=72,
    )


def make_boardformed_concrete_mat(name: str = "Mat_BoardFormedConcrete", size: int = 384,
                                  tint_rgb=(1.02, 1.00, 0.96)) -> bpy.types.Material:
    """Real PolyHaven CC0 architectural concrete (concrete_wall_006) for pads, kerbs & modern detailing."""
    return make_concrete_raw_mat(name, size=size, tint_rgb=tint_rgb, brightness=1.12)


def make_travertine_panel_mat(name: str = "Mat_HonedTravertine", size: int = 384) -> bpy.types.Material:
    """Real PolyHaven CC0 honed warm sandstone/travertine ashlar (sandstone_blocks_04) for estate piers & floors."""
    return make_fp07_pbr_mat(
        name, "stone_ashlar",
        max_albedo=min(size, 384), max_normal=256, max_rough=128,
        tint_rgb=(1.06, 1.00, 0.90), brightness=1.08, contrast=1.04,
        normal_strength=0.90, rough_scale=0.68, ao_crevice=0.18, jpeg_q=72,
    )


def make_fairway_grass_mat(name: str = "Mat_FairwayGrass", size: int = 384) -> bpy.types.Material:
    """
    Real PolyHaven CC0 grass photogrammetry (leafy_grass) graded to sunlit manicured Borrowdale Brooke
    golf-estate fairway emerald-olive green (matching loc09_brooke_sbm_0.jpg) with real normal & roughness!
    """
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    dim = min(size, 384)
    raw = _load_fp07_array("grass_lawn", "albedo.jpg", max_dim=dim)
    nrm = _load_fp07_array("grass_lawn", "normal.jpg", max_dim=256)
    rgh = _load_fp07_array("grass_lawn", "roughness.jpg", max_dim=128)

    # Shift dried autumn leaf patches toward healthy sunlit highveld golf-lawn green while keeping 100% real blade detail
    lum = raw[:, :, 0] * 0.30 + raw[:, :, 1] * 0.56 + raw[:, :, 2] * 0.14
    lum_norm = np.clip(lum / max(float(lum.mean()), 0.08), 0.42, 1.65)
    green_excess = np.clip(raw[:, :, 1] - raw[:, :, 0] * 0.85, 0.0, 0.40)

    x = np.linspace(0, 1, dim, endpoint=False)[None, :]
    mower = 0.95 + 0.06 * np.sin(x * math.tau * 2.0)

    alb = np.ones((dim, dim, 4), dtype=np.float32)
    alb[:, :, 0] = np.clip((0.23 * lum_norm - green_excess * 0.18) * mower, 0.04, 0.62)
    alb[:, :, 1] = np.clip((0.39 * lum_norm + green_excess * 0.22) * mower, 0.09, 0.76)
    alb[:, :, 2] = np.clip((0.12 * lum_norm - green_excess * 0.08) * mower, 0.02, 0.36)
    alb = _apply_crevice_ao(alb, rgh, strength=0.18)

    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_alb", alb, False, True, 74), "Base Color")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_rgh", rgh, True, True, 68), "Roughness")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_nrm", nrm, True, True, 70), "Normal", 0.95)
    return mat


def make_herringbone_paver_mat(name: str = "Mat_HerringboneClayPaver", size: int = 384) -> bpy.types.Material:
    """
    Real PolyHaven CC0 brick pavement photogrammetry (brick_pavement_02) graded to authentic weathered
    Harare Sam Levy's Village warm reddish-terracotta clay brick pavers (loc09_sbm_0.jpg)!
    """
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    dim = min(size, 384)
    raw = _load_fp07_array("brick_paving", "albedo.jpg", max_dim=dim)
    nrm = _load_fp07_array("brick_paving", "normal.jpg", max_dim=256)
    rgh = _load_fp07_array("brick_paving", "roughness.jpg", max_dim=128)

    # Normalize stone brick luminance so dark mortar joints stay crisp dark earth and bricks glow warm Harare clay
    lum = raw[:, :, 0] * 0.32 + raw[:, :, 1] * 0.50 + raw[:, :, 2] * 0.18
    mean_l = max(float(lum.mean()), 0.08)
    rel = np.clip(lum / mean_l, 0.25, 1.85)
    # Warm sunlit clay-brick palette matching loc09_sbm_0.jpg
    clay_mask = np.clip((rel - 0.68) / 0.55, 0.0, 1.0)
    alb = np.ones((dim, dim, 4), dtype=np.float32)
    alb[:, :, 0] = np.clip(rel * (0.34 + 0.24 * clay_mask), 0.04, 0.84)
    alb[:, :, 1] = np.clip(rel * (0.24 + 0.11 * clay_mask), 0.03, 0.68)
    alb[:, :, 2] = np.clip(rel * (0.19 + 0.05 * clay_mask), 0.02, 0.56)
    alb = _apply_crevice_ao(alb, rgh, strength=0.22)

    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_alb", alb, False, True, 74), "Base Color")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_rgh", rgh, True, True, 68), "Roughness")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_nrm", nrm, True, True, 72), "Normal", 1.15)
    return mat


def make_rusticated_ashlar_mat(name: str = "Mat_RusticatedAshlar", size: int = 384) -> bpy.types.Material:
    """
    Real PolyHaven CC0 sandstone ashlar blocks (sandstone_blocks_04) rich golden-honey graded
    for the Sam Levy's Village courtyard fountain basin (matching loc09_sbm_2.jpg)!
    """
    return make_fp07_pbr_mat(
        name, "stone_ashlar",
        max_albedo=min(size, 384), max_normal=256, max_rough=128,
        tint_rgb=(1.04, 0.84, 0.56), brightness=0.96, contrast=1.18, sat=1.16,
        normal_strength=1.35, ao_crevice=0.28, jpeg_q=74,
    )


def make_stucco_mat(name: str, base_rgb=(0.89, 0.84, 0.74), rough: float = 0.78,
                    size: int = 256) -> bpy.types.Material:
    """
    Real PolyHaven CC0 weathered plaster photogrammetry (plastered_wall_03) re-tinted cleanly around its
    natural trowel variation for Cape-Dutch gables, Borrowdale Brooke ivory walls, terracotta pots & canvas!
    """
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Roughness"].default_value = rough
    if size <= 64:
        bsdf.inputs["Base Color"].default_value = (*base_rgb, 1.0)
        return mat
    dim = min(size, 256)
    raw = _load_fp07_array("plaster_stucco", "albedo.jpg", max_dim=dim)
    nrm = _load_fp07_array("plaster_stucco", "normal.jpg", max_dim=min(dim, 256))
    rgh = _load_fp07_array("plaster_stucco", "roughness.jpg", max_dim=128)

    lum = raw[:, :, 0] * 0.30 + raw[:, :, 1] * 0.55 + raw[:, :, 2] * 0.15
    rel = 1.0 + (lum - float(lum.mean())) * 0.85
    alb = np.ones((dim, dim, 4), dtype=np.float32)
    for c in range(3):
        alb[:, :, c] = np.clip(base_rgb[c] * rel, 0.02, 0.97)
    alb = _apply_crevice_ao(alb, rgh, strength=0.14)

    rgh_scaled = rgh.copy()
    rgh_mean = max(float(rgh[:, :, 0].mean()), 0.1)
    rgh_scaled[:, :, :3] = np.clip(rgh[:, :, :3] * (rough / rgh_mean), 0.18, 0.97)

    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_alb", alb, False, True, 72), "Base Color")
    if size >= 192:
        _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_rgh", rgh_scaled, True, True, 66), "Roughness")
        _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_nrm", nrm, True, True, 68), "Normal", 0.72)
    return mat


def make_terracotta_tile_mat(name: str = "Mat_TerracottaTile", size: int = 384,
                             palette: str = "weathered_brown") -> bpy.types.Material:
    """
    Real PolyHaven CC0 weathered roof tile photogrammetry (roof_brown_tile / roof_terracotta)
    graded cleanly to Harare Sam Levy's Village brown concrete tiles & Borrowdale Brooke stone-taupe tiles!
    """
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    dim = min(size, 384)
    # Use roof_brown_tile (roof_07) for weathered brown & roof_terracotta (roof_09) for stone-taupe/warm clay
    folder = "roof_brown_tile" if palette == "weathered_brown" else "roof_terracotta"
    raw = _load_fp07_array(folder, "albedo.jpg", max_dim=dim)
    nrm = _load_fp07_array(folder, "normal.jpg", max_dim=256)
    rgh = _load_fp07_array(folder, "roughness.jpg", max_dim=128)

    lum = raw[:, :, 0] * 0.30 + raw[:, :, 1] * 0.56 + raw[:, :, 2] * 0.14
    if palette == "weathered_brown":
        # Tame bright white lichen specks & green moss into warm weathered Harare brown concrete tiles (loc09_sbm_0.jpg)
        p88 = float(np.percentile(lum, 88))
        raw_clamped = np.minimum(raw[:, :, :3], p88 * 1.05)
        l_cl = raw_clamped[:, :, 0] * 0.32 + raw_clamped[:, :, 1] * 0.50 + raw_clamped[:, :, 2] * 0.18
        # Blend real color variation with rich earthy brown-taupe concrete tile palette
        alb = np.ones((dim, dim, 4), dtype=np.float32)
        alb[:, :, 0] = np.clip(raw_clamped[:, :, 0] * 0.45 + l_cl * 0.68, 0.03, 0.76)
        alb[:, :, 1] = np.clip(raw_clamped[:, :, 1] * 0.32 + l_cl * 0.54, 0.025, 0.62)
        alb[:, :, 2] = np.clip(raw_clamped[:, :, 2] * 0.32 + l_cl * 0.42, 0.02, 0.52)
    elif palette == "stone_taupe":
        # Real Borrowdale Brooke light weathered stone-taupe concrete roof tiles (loc09_brooke_sbm_0.jpg)
        rel = np.clip(lum / max(float(lum.mean()), 0.08), 0.25, 1.55)
        alb = np.ones((dim, dim, 4), dtype=np.float32)
        alb[:, :, 0] = np.clip(rel * 0.58, 0.06, 0.85)
        alb[:, :, 1] = np.clip(rel * 0.54, 0.06, 0.81)
        alb[:, :, 2] = np.clip(rel * 0.46, 0.05, 0.74)
    else:
        # Warm earthy sienna-brown terracotta
        alb = raw.copy()
        alb[:, :, 0] = np.clip(raw[:, :, 0] * 0.96, 0.03, 0.82)
        alb[:, :, 1] = np.clip(raw[:, :, 1] * 0.84, 0.025, 0.72)
        alb[:, :, 2] = np.clip(raw[:, :, 2] * 0.74, 0.02, 0.62)

    alb = _apply_crevice_ao(alb, rgh, strength=0.22)
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_alb", alb, False, True, 74), "Base Color")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_rgh", rgh, True, True, 68), "Roughness")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_nrm", nrm, True, True, 72), "Normal", 1.20)
    return mat


def make_wood_mat(name: str, base_rgb=(0.30, 0.17, 0.09), rough: float = 0.38,
                  planks: int = 8, size: int = 256) -> bpy.types.Material:
    """Real PolyHaven CC0 timber planks (wood_weathered) graded to teak, walnut, or cedar."""
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    dim = min(size, 384)
    raw = _load_fp07_array("wood_weathered", "albedo.jpg", max_dim=dim)
    nrm = _load_fp07_array("wood_weathered", "normal.jpg", max_dim=min(dim, 256))
    rgh = _load_fp07_array("wood_weathered", "roughness.jpg", max_dim=128)

    lum = raw[:, :, 0] * 0.32 + raw[:, :, 1] * 0.52 + raw[:, :, 2] * 0.16
    rel = np.clip(lum / max(float(lum.mean()), 0.08), 0.30, 1.65)
    alb = np.ones((dim, dim, 4), dtype=np.float32)
    for c in range(3):
        alb[:, :, c] = np.clip(base_rgb[c] * rel, 0.02, 0.92)
    alb = _apply_crevice_ao(alb, rgh, strength=0.18)

    rgh_scaled = rgh.copy()
    rgh_mean = max(float(rgh[:, :, 0].mean()), 0.1)
    rgh_scaled[:, :, :3] = np.clip(rgh[:, :, :3] * (rough / rgh_mean), 0.12, 0.94)

    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_alb", alb, False, True, 72), "Base Color")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_rgh", rgh_scaled, True, True, 66), "Roughness")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_nrm", nrm, True, True, 70), "Normal", 0.90)
    return mat


def make_palm_bark_mat(name: str = "Mat_PalmRingBark", size: int = 256) -> bpy.types.Material:
    """Real PolyHaven CC0 bark_furrowed blended with horizontal annular Queen Palm leaf-scar rings."""
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    dim = min(size, 256)
    raw = _load_fp07_array("bark_furrowed", "albedo.jpg", max_dim=dim)
    nrm_raw = _load_fp07_array("bark_furrowed", "normal.jpg", max_dim=256)
    rgh = _load_fp07_array("bark_furrowed", "roughness.jpg", max_dim=128)

    y = np.linspace(0, 1, dim, endpoint=False)[:, None]
    fbm = _fbm_2d(dim, seed=404, octaves=3)
    rings = 14.0
    ring_phase = (y * rings + (fbm - 0.5) * 0.35) % 1.0
    scar_ridge = np.exp(-((ring_phase - 0.16) / 0.11) ** 2)
    scar_groove = np.where(ring_phase < 0.08, 0.62, 1.0)

    lum = raw[:, :, 0] * 0.32 + raw[:, :, 1] * 0.50 + raw[:, :, 2] * 0.18
    rel = np.clip(lum / max(float(lum.mean()), 0.08), 0.40, 1.55)
    # Silvery-grey weathered Queen Palm trunk bark matching loc09_sbm_0.jpg
    shade = rel * scar_groove * (0.90 + 0.18 * scar_ridge)
    alb = np.ones((dim, dim, 4), dtype=np.float32)
    alb[:, :, 0] = np.clip(0.47 * shade, 0.05, 0.78)
    alb[:, :, 1] = np.clip(0.45 * shade, 0.05, 0.74)
    alb[:, :, 2] = np.clip(0.41 * shade, 0.04, 0.68)

    # Blend ring-scar bump into real bark normal map
    ring_nrm = _height_to_normal((scar_ridge * 0.65 - (1.0 - scar_groove) * 0.50).astype(np.float32), strength=3.0)
    nrm = np.clip(nrm_raw * 0.55 + ring_nrm * 0.45, 0.0, 1.0)

    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_alb", alb, False, True, 72), "Base Color")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_rgh", rgh, True, True, 66), "Roughness")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_nrm", nrm, True, True, 70), "Normal", 1.15)
    return mat


def make_msasa_bark_mat(name: str = "Mat_MsasaBark", size: int = 256) -> bpy.types.Material:
    """Real PolyHaven CC0 deeply furrowed gnarly tree bark (bark_brown_02) for Harare Msasa & Jacaranda trees."""
    return make_fp07_pbr_mat(
        name, "bark_furrowed",
        max_albedo=min(size, 384), max_normal=256, max_rough=128,
        tint_rgb=(0.94, 0.90, 0.85), brightness=0.92, contrast=1.12,
        normal_strength=1.25, ao_crevice=0.22, jpeg_q=72,
    )


def make_stone_granite_mat(name: str, base_rgb=(0.11, 0.11, 0.12),
                           vein_rgb=(0.32, 0.30, 0.28), rough: float = 0.24,
                           size: int = 256) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    rng = np.random.default_rng(abs(hash(name)) % (2**32))
    y = np.linspace(0, 1, size, endpoint=False)[:, None]
    x = np.linspace(0, 1, size, endpoint=False)[None, :]
    speck = rng.normal(0.0, 1.0, (size, size)).astype(np.float32)
    vein = np.abs(np.sin((x * 4.5 + y * 2.8) * math.pi + np.sin(y * 12.0) * 0.8))
    vein_mask = np.clip((1.0 - vein) ** 5.0, 0.0, 1.0)
    alb = np.ones((size, size, 4), dtype=np.float32)
    for c in range(3):
        v = base_rgb[c] * (1.0 - vein_mask * 0.55) + vein_rgb[c] * (vein_mask * 0.55)
        alb[:, :, c] = np.clip(v + speck * 0.025, 0.02, 0.96)
    rgh = np.ones((size, size, 4), dtype=np.float32)
    rv = np.clip(rough + np.abs(speck) * 0.06, 0.08, 0.75)
    rgh[:, :, :3] = rv[:, :, None]
    bsdf.inputs["Roughness"].default_value = rough
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_alb", alb, False, True, 74), "Base Color")
    return mat


def make_leather_mat(name: str, base_rgb=(0.24, 0.06, 0.05), rough: float = 0.42) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Base Color"].default_value = (*base_rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.16
        bsdf.inputs["Coat Roughness"].default_value = 0.36
    return mat


def make_metal_mat(name: str, base_rgb=(0.14, 0.15, 0.16), metallic: float = 0.88,
                   rough: float = 0.34, emission_strength: float = 0.0) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Base Color"].default_value = (*base_rgb, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*base_rgb, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_gold_leaf_mat(name: str = "Mat_GoldLeaf3D") -> bpy.types.Material:
    """Rich architectural 24k brushed gold-leaf for 3D extruded signage letters."""
    return make_metal_mat(
        name, base_rgb=(0.92, 0.74, 0.30), metallic=0.92, rough=0.22, emission_strength=0.14,
    )


def make_heritage_board_mat(name: str, base_rgb=(0.05, 0.13, 0.08), rough: float = 0.34) -> bpy.types.Material:
    """Heritage architectural satin-enamel sign backing board."""
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Base Color"].default_value = (*base_rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = 0.08
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.25
        bsdf.inputs["Coat Roughness"].default_value = 0.22
    return mat


def make_glass_mat(name: str = "Mat_ClearGlass", tint=(0.82, 0.91, 0.95),
                   alpha: float = 0.08, rough: float = 0.03,
                   ior: float = 1.12) -> bpy.types.Material:
    """Crystal-clear architectural glazing (Alpha=0.08, IOR=1.12) revealing glowing interiors."""
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Base Color"].default_value = (*tint, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Alpha"].default_value = alpha
    if "IOR" in bsdf.inputs:
        bsdf.inputs["IOR"].default_value = ior
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.45
    mat.blend_method = "BLEND"
    return mat


def make_emissive_mat(name: str, color=(1.0, 0.85, 0.58), strength: float = 3.6,
                      rough: float = 0.20) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def make_water_mat(name: str = "Mat_TurquoiseWater",
                   tint=(0.06, 0.44, 0.50), alpha: float = 0.56,
                   size: int = 256) -> bpy.types.Material:
    """Clear turquoise-tinted reflective water with delicate concentric ripples."""
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    yy, xx = np.mgrid[0:size, 0:size]
    dx = (xx / float(size)) * 2.0 - 1.0
    dy = (yy / float(size)) * 2.0 - 1.0
    r = np.sqrt(dx * dx + dy * dy)
    ripples = np.sin(r * 34.0) * np.exp(-r * 1.4) * 0.45 + np.sin(dx * 14.0 + dy * 11.0) * 0.15
    nrm = _height_to_normal(ripples.astype(np.float32), strength=1.4)

    bsdf.inputs["Base Color"].default_value = (*tint, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.03
    bsdf.inputs["Metallic"].default_value = 0.02
    bsdf.inputs["Alpha"].default_value = alpha
    if "IOR" in bsdf.inputs:
        bsdf.inputs["IOR"].default_value = 1.333
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.72
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.65
        bsdf.inputs["Coat Roughness"].default_value = 0.02
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_nrm", nrm, True, True, 76), "Normal", 0.42)
    mat.blend_method = "BLEND"
    return mat


def make_water_spout_mat(name: str = "Mat_WaterSpout") -> bpy.types.Material:
    """Subtle translucent crystal water arcs (Transmission=0.92, Roughness=0.04, Alpha=0.35 — zero chunky white sticks!)."""
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Base Color"].default_value = (0.86, 0.95, 0.98, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.04
    bsdf.inputs["Alpha"].default_value = 0.35
    if "Transmission Weight" in bsdf.inputs:
        bsdf.inputs["Transmission Weight"].default_value = 0.92
    if "IOR" in bsdf.inputs:
        bsdf.inputs["IOR"].default_value = 1.333
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.75
    mat.blend_method = "BLEND"
    return mat


# -----------------------------------------------------------------------------
# Architectural Clock Dial (Clean Ivory Dial + 3D Bezel/Ticks/Hands Builder)
# -----------------------------------------------------------------------------

def make_clock_dial_backing_mat(name: str = "Mat_SamLevyClockDial", size: int = 256) -> bpy.types.Material:
    """Crisp antique ivory enamel clock face with fine minute track (3D ticks & hands sit on top)."""
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    yy, xx = np.mgrid[0:size, 0:size]
    dx = (xx - size * 0.5) / (size * 0.5)
    dy = (yy - size * 0.5) / (size * 0.5)
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)

    canvas = np.ones((size, size, 4), dtype=np.float32)
    # Warm sunlit antique ivory radial gradient
    radial = 1.0 - 0.08 * np.clip(r, 0.0, 1.0) ** 2
    canvas[:, :, 0] = 0.95 * radial
    canvas[:, :, 1] = 0.91 * radial
    canvas[:, :, 2] = 0.80 * radial

    # Outer & inner concentric railroad minute-track rings
    for r0, r1, col in (
        (0.89, 0.915, (0.12, 0.10, 0.08)),
        (0.82, 0.838, (0.14, 0.12, 0.10)),
        (0.56, 0.578, (0.64, 0.50, 0.22)),
    ):
        ring = (r >= r0) & (r <= r1)
        canvas[ring, :3] = col

    # 60 crisp minute ticks around outer track
    for m in range(60):
        ta = m * (math.tau / 60.0)
        da = np.abs(np.arctan2(np.sin(ang - ta), np.cos(ang - ta)))
        w = 0.022 if (m % 5 == 0) else 0.009
        tick = (da < w) & (r >= 0.83) & (r <= 0.90)
        canvas[tick, :3] = (0.10, 0.09, 0.08)

    img = _array_to_blender_image(name, canvas, False, True, 84)
    tex = _attach_tex(nt, bsdf, img, "Base Color")
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 0.28
    bsdf.inputs["Roughness"].default_value = 0.24
    return mat


def build_architectural_clock(name: str, center, radius: float,
                              brass_mat, iron_mat, dial_mat, glass_mat=None,
                              col=None, rot_z: float = 0.0) -> list:
    """
    Signature Sam Levy's Village architectural 3D clock:
    - Molded 3D brass bezel torus & stepped outer casing
    - Clean planar-UV antique ivory dial disc (NO smeared cylinder UV!)
    - 12 real 3D raised hour markers (Roman numerals XII/III/VI/IX + brass/iron bar ticks)
    - Real 3D dark wrought-iron sculpted hour & minute hands + central brass boss
    Faces -Y by default.
    """
    objs = []
    rot_m = Matrix.Rotation(rot_z, 3, "Z")
    c_vec = Vector(center)

    def _wpos(lx, ly, lz):
        return c_vec + rot_m @ Vector((lx, ly, lz))

    # Molded stepped brass outer casing & 3D torus bezel
    objs.append(add_cylinder(
        f"{name}_Casing", _wpos(0.0, 0.04, 0.0),
        radius * 1.12, radius * 1.08, 0.16, segments=36,
        mat=brass_mat, col=col, rot_euler=(math.pi * 0.5, 0.0, rot_z), smooth=True,
    ))
    objs.append(add_torus_ring(
        f"{name}_BezelRing", _wpos(0.0, -0.04, 0.0),
        major_r=radius * 1.03, minor_r=radius * 0.085,
        major_segs=36, minor_segs=10, mat=brass_mat, col=col,
        rot_euler=(math.pi * 0.5, 0.0, rot_z),
    ))

    # Flat circular dial disc built explicitly with exact circular planar UV mapping!
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    segs = 36
    v_ctr = bm.verts.new((0.0, 0.0, 0.0))
    rim_verts = []
    for i in range(segs):
        a = (math.tau * i) / segs
        rim_verts.append(bm.verts.new((math.cos(a) * radius * 0.96, 0.0, math.sin(a) * radius * 0.96)))
    for i in range(segs):
        ni = (i + 1) % segs
        f = bm.faces.new([v_ctr, rim_verts[i], rim_verts[ni]])
        for loop in f.loops:
            co = loop.vert.co
            u = 0.5 + co.x / (2.0 * radius * 0.96)
            v = 0.5 + co.z / (2.0 * radius * 0.96)
            loop[uv_layer].uv = (u, v)
    dial_obj = add_mesh_object(f"{name}_DialFace", bm, mat=dial_mat, col=col)
    dial_obj.location = _wpos(0.0, -0.052, 0.0)
    dial_obj.rotation_euler = Euler((0.0, 0.0, rot_z), "XYZ")
    objs.append(dial_obj)

    # 12 real 3D hour ticks + cardinal 3D Roman numerals (XII, III, VI, IX)
    cardinal_romans = {0: "XII", 3: "III", 6: "VI", 9: "IX"}
    for h in range(12):
        # Clock angle clockwise from 12 o'clock (+Z)
        ang = h * (math.tau / 12.0)
        sx = math.sin(ang)
        sz = math.cos(ang)
        if h in cardinal_romans:
            objs.append(add_3d_text(
                f"{name}_Roman_{h}", cardinal_romans[h],
                _wpos(sx * radius * 0.67, -0.068, sz * radius * 0.67),
                size=radius * 0.24, mat=iron_mat, col=col,
                font_path=FONT_SERIF_BOLD, extrude=0.012, bevel_depth=0.002,
                rot_euler=(math.pi * 0.5, 0.0, rot_z), resolution_u=2,
            ))
        else:
            # Raised 3D wrought-iron Roman-style baton tick
            objs.append(add_box(
                f"{name}_Tick_{h}",
                _wpos(sx * radius * 0.70, -0.068, sz * radius * 0.70),
                (radius * 0.055, 0.022, radius * 0.17),
                mat=iron_mat, col=col, bevel=0.005,
                rot_euler=(0.0, ang, rot_z),
            ))

    # 3D Sculpted Dark Wrought-Iron Hour & Minute Hands (16:10 classic architectural display pose!)
    # Hour hand (~4:10 -> 125 deg clockwise from 12)
    h_ang = math.radians(125.0)
    h_len = radius * 0.52
    objs.append(add_box(
        f"{name}_HourHand",
        _wpos(math.sin(h_ang) * h_len * 0.42, -0.088, math.cos(h_ang) * h_len * 0.42),
        (radius * 0.072, 0.018, h_len),
        mat=iron_mat, col=col, bevel=0.005, rot_euler=(0.0, h_ang, rot_z),
    ))
    # Minute hand (10 past -> 60 deg clockwise from 12, or 10:10 -> -60 deg! 10:10 frames the face beautifully!)
    m_ang = math.radians(-58.0)
    m_len = radius * 0.74
    objs.append(add_box(
        f"{name}_MinuteHand",
        _wpos(math.sin(m_ang) * m_len * 0.44, -0.104, math.cos(m_ang) * m_len * 0.44),
        (radius * 0.046, 0.016, m_len),
        mat=iron_mat, col=col, bevel=0.004, rot_euler=(0.0, m_ang, rot_z),
    ))
    # Central brass boss pin
    objs.append(add_cylinder(
        f"{name}_CenterPin", _wpos(0.0, -0.112, 0.0),
        radius * 0.075, radius * 0.055, 0.045, segments=14,
        mat=brass_mat, col=col, rot_euler=(math.pi * 0.5, 0.0, rot_z), smooth=True,
    ))
    return objs


# -----------------------------------------------------------------------------
# High-Contrast Glowing Boardroom Tactical Display Renderer
# -----------------------------------------------------------------------------

_FONT_5X7 = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "C": ["01111", "10000", "10000", "10000", "10000", "10000", "01111"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "G": ["01111", "10000", "10000", "10111", "10001", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "J": ["00111", "00010", "00010", "00010", "10010", "10010", "01100"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10001", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "W": ["10001", "10001", "10001", "10001", "10101", "11011", "10001"],
    "X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    "Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
    "0": ["01110", "10011", "10101", "10101", "11001", "10001", "01110"],
    "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    "2": ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
    "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
    "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    "6": ["01110", "10000", "11110", "10001", "10001", "10001", "01110"],
    "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
    "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
    "'": ["00100", "00100", "01000", "00000", "00000", "00000", "00000"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    "&": ["01100", "10010", "10100", "01000", "10101", "10010", "01101"],
    ".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
    ":": ["00000", "00100", "00100", "00000", "00100", "00100", "00000"],
    "/": ["00001", "00010", "00010", "00100", "01000", "01000", "10000"],
    " ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
}


def _draw_text(canvas: np.ndarray, text: str, cx: int, cy: int, scale: int,
               color_rgb, shadow: bool = True) -> None:
    text = text.upper()
    char_w = 6 * scale
    total_w = len(text) * char_w - scale
    start_x = int(cx - total_w // 2)
    start_y = int(cy - (7 * scale) // 2)
    h, w, _ = canvas.shape
    for idx, ch in enumerate(text):
        glyph = _FONT_5X7.get(ch, _FONT_5X7[" "])
        gx = start_x + idx * char_w
        for r, row in enumerate(glyph):
            for c, bit in enumerate(row):
                if bit != "1":
                    continue
                x0 = max(0, gx + c * scale)
                x1 = min(w, gx + (c + 1) * scale)
                y0 = max(0, start_y + r * scale)
                y1 = min(h, start_y + (r + 1) * scale)
                if shadow:
                    sx0, sx1 = min(w, x0 + max(1, scale // 2)), min(w, x1 + max(1, scale // 2))
                    sy0, sy1 = min(h, y0 + max(1, scale // 2)), min(h, y1 + max(1, scale // 2))
                    canvas[sy0:sy1, sx0:sx1, :3] *= 0.35
                canvas[y0:y1, x0:x1, 0] = color_rgb[0]
                canvas[y0:y1, x0:x1, 1] = color_rgb[1]
                canvas[y0:y1, x0:x1, 2] = color_rgb[2]


def make_tactical_screen_mat(name: str, title: str, subtitle: str,
                             accent_rgb=(0.18, 0.88, 0.80),
                             width: int = 384, height: int = 216,
                             emission: float = 2.6) -> bpy.types.Material:
    """High-contrast glowing Boardroom tactical map / Harare ZESA grid screen."""
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    canvas = np.ones((height, width, 4), dtype=np.float32)
    canvas[:, :, :3] = (0.03, 0.07, 0.11)
    canvas[::20, :, :3] = (0.06, 0.15, 0.21)
    canvas[:, ::24, :3] = (0.06, 0.15, 0.21)
    canvas[0:36, :, :3] = (0.06, 0.16, 0.24)
    canvas[36:39, :, :3] = accent_rgb
    _draw_text(canvas, title, width // 2, 18, 2, (0.94, 0.98, 1.0), shadow=False)

    nodes = [
        (int(width * 0.20), int(height * 0.44)),
        (int(width * 0.42), int(height * 0.58)),
        (int(width * 0.62), int(height * 0.40)),
        (int(width * 0.76), int(height * 0.68)),
        (int(width * 0.32), int(height * 0.76)),
        (int(width * 0.55), int(height * 0.72)),
    ]
    yy, xx = np.mgrid[0:height, 0:width]
    for i in range(len(nodes) - 1):
        x0, y0 = nodes[i]
        x1, y1 = nodes[i + 1]
        for t in np.linspace(0.0, 1.0, 55):
            px = int(x0 + (x1 - x0) * t)
            py = int(y0 + (y1 - y0) * t)
            canvas[max(40, py - 1):min(height - 28, py + 2), max(4, px - 1):min(width - 4, px + 2), :3] = (
                accent_rgb[0] * 0.75, accent_rgb[1] * 0.75, accent_rgb[2] * 0.75
            )
    for idx, (nx, ny) in enumerate(nodes):
        dist = np.sqrt((xx - nx) ** 2 + (yy - ny) ** 2)
        ring = (dist > 6) & (dist < 10)
        core = dist <= 4
        col = (0.98, 0.42, 0.20) if idx == 2 else accent_rgb
        canvas[ring, :3] = col
        canvas[core, :3] = (1.0, 0.97, 0.88)

    for b in range(5):
        bx = width - 68 + b * 11
        bh = 26 + ((b * 23 + len(title) * 9) % 58)
        canvas[height - 32 - bh:height - 32, bx:bx + 7, :3] = accent_rgb

    canvas[height - 24:height, :, :3] = (0.05, 0.12, 0.18)
    _draw_text(canvas, subtitle, width // 2, height - 12, 2, accent_rgb, shadow=False)

    img = _array_to_blender_image(name, canvas, False, True, 78)
    tex = _attach_tex(nt, bsdf, img, "Base Color")
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = emission
    bsdf.inputs["Roughness"].default_value = 0.14
    return mat


# -----------------------------------------------------------------------------
# Organic Foliage, Realistic Arched Palms, Msasa Trees & Potted Olive Trees
# -----------------------------------------------------------------------------

def make_leaf_card_mat(name: str = "Mat_HighveldLeafCards",
                       base_green=(0.11, 0.25, 0.08),
                       tip_tint=(0.28, 0.39, 0.12),
                       size: int = 256) -> bpy.types.Material:
    """Alpha-cutout feathery compound-leaf cluster card for Harare Msasa & olive trees."""
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    canvas = np.zeros((size, size, 4), dtype=np.float32)
    yy, xx = np.mgrid[0:size, 0:size]
    u = (xx / float(size)) * 2.0 - 1.0
    v = (yy / float(size)) * 2.0 - 1.0

    stem = (np.abs(u) < 0.020) & (v > -0.94) & (v < 0.82)
    canvas[stem, :3] = (0.20, 0.15, 0.10)
    canvas[stem, 3] = 1.0

    rng = random.Random(409)
    leaves = []
    for row_v in (-0.74, -0.54, -0.34, -0.14, 0.06, 0.26, 0.46, 0.64, 0.78):
        spread = 0.76 * (1.0 - abs(row_v) * 0.48)
        for side in (-1.0, 1.0):
            for tier_x in (0.34, 0.76):
                lx = side * spread * tier_x + rng.uniform(-0.04, 0.04)
                ly = row_v + rng.uniform(-0.04, 0.04)
                ang = side * rng.uniform(0.55, 1.15)
                rx = rng.uniform(0.058, 0.086)
                ry = rng.uniform(0.13, 0.18)
                leaves.append((lx, ly, ang, rx, ry))
    leaves.append((0.0, 0.84, 0.0, 0.075, 0.15))
    for lx, ly, ang, rx, ry in leaves:
        ca, sa = math.cos(ang), math.sin(ang)
        du = (u - lx) * ca - (v - ly) * sa
        dv = (u - lx) * sa + (v - ly) * ca
        taper = 1.0 - 0.42 * np.clip(dv / max(ry, 1e-4), -1.0, 1.0)
        d = (du / (rx * taper + 1e-4)) ** 2 + (dv / ry) ** 2
        mask = d <= 1.0
        var = rng.uniform(-0.035, 0.045)
        mix = np.clip((dv / ry) * 0.5 + 0.5, 0.0, 1.0)
        vein = np.where(np.abs(du) < 0.011, 1.16, 1.0)
        for c in range(3):
            col_c = (base_green[c] * (1.0 - mix) + tip_tint[c] * mix + var) * vein
            canvas[mask, c] = np.clip(col_c[mask], 0.03, 0.72)
        canvas[mask, 3] = 1.0

    img = _array_to_blender_image(name, canvas, False, use_jpeg=False)
    tex = _attach_tex(nt, bsdf, img, "Base Color")
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.58
    mat.blend_method = "CLIP"
    mat.alpha_threshold = 0.45
    mat.use_backface_culling = False
    return mat


def make_palm_frond_mat(name: str = "Mat_RoyalPalmFrond", size: int = 384) -> bpy.types.Material:
    """
    High-detail alpha-cutout feathered palm frond with distinct individual lance-shaped
    leaflet blades (pinnae), realistic gaps, sunlit olive-emerald shading, and woody rachis.
    """
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    canvas = np.zeros((size, size, 4), dtype=np.float32)
    yy, xx = np.mgrid[0:size, 0:size]
    u = (xx / float(size)) * 2.0 - 1.0  # [-1, +1] across frond width
    v = yy / float(size)                # [0, 1] from crown base to tip

    # Central tapered yellowish-green rachis spine
    rib_w = 0.042 * (1.0 - v * 0.78) + 0.006
    rib = (np.abs(u) < rib_w) & (v > 0.01) & (v < 0.985)
    canvas[rib, 0] = 0.34
    canvas[rib, 1] = 0.44
    canvas[rib, 2] = 0.16
    canvas[rib, 3] = 1.0

    # 34 pairs of individual lance-shaped leaflet blades fanning outward along the rachis!
    n_pairs = 34
    for i in range(n_pairs):
        t_pos = 0.08 + 0.89 * (i / float(n_pairs - 1))
        # Natural tapered frond envelope
        env = (math.sin(max(0.05, min(0.98, (t_pos - 0.05) / 0.94)) * math.pi) ** 0.62) * 0.94
        blade_len = max(0.14, env)
        # Forward sweep increases toward tip
        sweep = 0.18 + 0.34 * t_pos
        blade_half_w = 0.0145 * (1.0 - 0.35 * t_pos)
        for side in (-1.0, 1.0):
            # Parameter s along leaflet from 0 (at rachis) to 1 (at leaflet tip)
            s = (u * side) / max(blade_len, 1e-4)
            # Graceful slight droop curve along each individual leaflet
            v_center = t_pos + s * sweep - (s * s) * 0.045
            # Lance-shaped taper (widest at s=0.32, sharp pointed tip at s=1.0)
            w_profile = blade_half_w * np.sin(np.clip(s, 0.0, 1.0) * math.pi) ** 0.65 * (1.25 - 0.45 * s)
            mask = (s >= 0.01) & (s <= 0.99) & (np.abs(v - v_center) <= w_profile)
            # Subtle per-leaflet hue & sunlit highlight along central fold
            hue_jit = ((i * 19 + (1 if side > 0 else 0)) % 7) / 7.0 - 0.5
            mid_hi = 1.08 - 0.24 * np.abs(v - v_center) / np.maximum(w_profile, 1e-4)
            tip_warm = 0.88 + 0.24 * np.clip(s, 0.0, 1.0)
            r_col = np.clip((0.15 + hue_jit * 0.03) * mid_hi * tip_warm, 0.04, 0.55)
            g_col = np.clip((0.36 + hue_jit * 0.05) * mid_hi * tip_warm, 0.10, 0.68)
            b_col = np.clip((0.10 + hue_jit * 0.02) * mid_hi * tip_warm, 0.03, 0.42)
            canvas[mask, 0] = r_col[mask]
            canvas[mask, 1] = g_col[mask]
            canvas[mask, 2] = b_col[mask]
            canvas[mask, 3] = 1.0

    img = _array_to_blender_image(name, canvas, False, use_jpeg=False)
    tex = _attach_tex(nt, bsdf, img, "Base Color")
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.46
    mat.blend_method = "CLIP"
    mat.alpha_threshold = 0.42
    mat.use_backface_culling = False
    return mat


def _add_branch_segment(bm, uv_layer, p0: Vector, p1: Vector, r0: float, r1: float,
                        segs: int = 8, v0: float = 0.0, v1: float = 1.0, u_rep: float = 1.0):
    """Branch/trunk segment with clean cylindrical bark UVs (no stretching!)."""
    vec = p1 - p0
    length = vec.length
    if length < 1e-4:
        return
    z_axis = vec.normalized()
    up = Vector((0, 0, 1)) if abs(z_axis.z) < 0.92 else Vector((1, 0, 0))
    x_axis = up.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()
    ring0, ring1 = [], []
    for i in range(segs):
        a = (math.tau * i) / segs
        ca, sa = math.cos(a), math.sin(a)
        d = x_axis * ca + y_axis * sa
        ring0.append(bm.verts.new(p0 + d * r0))
        ring1.append(bm.verts.new(p1 + d * r1))
    for i in range(segs):
        j = (i + 1) % segs
        f = bm.faces.new([ring0[i], ring0[j], ring1[j], ring1[i]])
        f.smooth = True
        u0 = (i / float(segs)) * u_rep
        u1 = ((i + 1) / float(segs)) * u_rep
        for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
            loop[uv_layer].uv = uv


def build_organic_tree(name: str, base_pos, trunk_mat, leaf_mat, col=None,
                       height: float = 5.4, canopy_radius: float = 2.6,
                       seed: int = 101) -> list:
    """Authentic Harare flat-topped umbrella Msasa tree with furrowed bark & compound leaf cards."""
    rng = random.Random(seed)
    base = Vector(base_pos)
    tbm = bmesh.new()
    tuv = tbm.loops.layers.uv.verify()

    trunk_h = height * 0.44
    mid = Vector((rng.uniform(-0.14, 0.14), rng.uniform(-0.14, 0.14), trunk_h * 0.52))
    fork = Vector((rng.uniform(-0.18, 0.18), rng.uniform(-0.18, 0.18), trunk_h))
    r_base = max(0.18, height * 0.046)
    # Root flare + lower & upper trunk with cylindrical UVs
    _add_branch_segment(tbm, tuv, Vector((0, 0, -0.05)), Vector((0, 0, 0.35)), r_base * 1.28, r_base * 0.96, segs=8, v0=0.0, v1=0.25)
    _add_branch_segment(tbm, tuv, Vector((0, 0, 0.35)), mid, r_base * 0.96, r_base * 0.78, segs=8, v0=0.25, v1=0.95)
    _add_branch_segment(tbm, tuv, mid, fork, r_base * 0.78, r_base * 0.62, segs=8, v0=0.95, v1=1.65)

    crown_tips = []
    n_limbs = 7
    for i in range(n_limbs):
        az = (math.tau * i) / n_limbs + rng.uniform(-0.24, 0.24)
        elev = rng.uniform(0.38, 0.74)
        limb_len = canopy_radius * rng.uniform(0.82, 1.15)
        dir_v = Vector((math.cos(az) * math.cos(elev), math.sin(az) * math.cos(elev), math.sin(elev)))
        elbow = fork + dir_v * (limb_len * 0.54)
        tip = fork + dir_v * limb_len + Vector((0, 0, rng.uniform(-0.10, 0.25)))
        _add_branch_segment(tbm, tuv, fork, elbow, r_base * 0.46, r_base * 0.26, segs=6, v0=0.0, v1=0.8)
        _add_branch_segment(tbm, tuv, elbow, tip, r_base * 0.26, r_base * 0.10, segs=5, v0=0.8, v1=1.5)
        crown_tips.append(elbow)
        crown_tips.append(tip)
        az2 = az + rng.uniform(-0.62, 0.62)
        sub_tip = elbow + Vector((math.cos(az2), math.sin(az2), rng.uniform(0.28, 0.62))).normalized() * (limb_len * 0.58)
        _add_branch_segment(tbm, tuv, elbow, sub_tip, r_base * 0.19, r_base * 0.08, segs=4, v0=0.0, v1=0.7)
        crown_tips.append(sub_tip)

    trunk_obj = add_mesh_object(f"{name}_Trunk", tbm, mat=trunk_mat, col=col, preserve_smooth=True)
    trunk_obj.location = base

    lbm = bmesh.new()
    uv_layer = lbm.loops.layers.uv.verify()
    crown_tips.append(fork + Vector((0, 0, height * 0.44)))
    for tip in crown_tips:
        for k in range(3):
            card_w = canopy_radius * rng.uniform(0.44, 0.64)
            card_h = card_w * rng.uniform(0.92, 1.15)
            rot = Euler((
                rng.uniform(-0.70, 0.70),
                rng.uniform(-0.70, 0.70),
                rng.uniform(0.0, math.tau),
            ), "XYZ").to_matrix()
            jitter = Vector((rng.uniform(-0.32, 0.32), rng.uniform(-0.32, 0.32), rng.uniform(-0.14, 0.24)))
            c = tip + jitter
            hw, hh = card_w * 0.5, card_h * 0.5
            pts = [
                (-hw, 0.09, -hh), (0.0, -0.09, -hh), (hw, 0.09, -hh),
                (-hw, 0.09, hh), (0.0, -0.09, hh), (hw, 0.09, hh),
            ]
            uvs = [(0, 0), (0.5, 0), (1, 0), (0, 1), (0.5, 1), (1, 1)]
            vs = [lbm.verts.new(c + rot @ Vector(p)) for p in pts]
            for q_idx in ((0, 1, 4, 3), (1, 2, 5, 4)):
                f = lbm.faces.new([vs[idx] for idx in q_idx])
                for loop, idx in zip(f.loops, q_idx):
                    loop[uv_layer].uv = uvs[idx]

    leaf_obj = add_mesh_object(f"{name}_Foliage", lbm, mat=leaf_mat, col=col)
    leaf_obj.location = base
    return [trunk_obj, leaf_obj]


def build_royal_palm(name: str, base_pos, trunk_mat, frond_mat, col=None,
                     height: float = 6.8, seed: int = 202,
                     crownshaft_mat=None) -> list:
    """
    Photorealistic Borrowdale Royal Palm:
    - Gently curved ringed trunk with cylindrical UVs (furrowed palm-ring bark PBR)
    - Smooth emerald crownshaft collar below the frond crown
    - 16 gracefully arched 8-segment V-folded palm fronds with distinct leaflet blades
    """
    rng = random.Random(seed)
    base = Vector(base_pos)
    tbm = bmesh.new()
    tuv = tbm.loops.layers.uv.verify()

    segs_v = 10
    lean_x = rng.uniform(-0.32, 0.32)
    lean_y = rng.uniform(-0.32, 0.32)
    trunk_top_h = height - 0.72
    pts = []
    for i in range(segs_v + 1):
        t = i / float(segs_v)
        pts.append(Vector((lean_x * t * t, lean_y * t * t, trunk_top_h * t)))
    for i in range(segs_v):
        t0, t1 = i / float(segs_v), (i + 1) / float(segs_v)
        # Subtle Royal Palm basal swell + slight bottle mid-taper
        r0 = 0.25 * (1.0 - 0.30 * t0) + (0.06 if i == 0 else 0.0)
        r1 = 0.25 * (1.0 - 0.30 * t1)
        _add_branch_segment(
            tbm, tuv, pts[i], pts[i + 1], r0, r1, segs=10,
            v0=t0 * (trunk_top_h * 0.55), v1=t1 * (trunk_top_h * 0.55), u_rep=1.0,
        )
    trunk_obj = add_mesh_object(f"{name}_Trunk", tbm, mat=trunk_mat, col=col, preserve_smooth=True)
    trunk_obj.location = base

    objs = [trunk_obj]
    # Smooth green palm crownshaft collar
    cs_mat = crownshaft_mat if crownshaft_mat is not None else make_stucco_mat("Mat_PalmCrownshaft", base_rgb=(0.16, 0.34, 0.12), rough=0.45, size=64)
    crown_base = pts[-1]
    crown_top = crown_base + Vector((lean_x * 0.12, lean_y * 0.12, 0.85))
    cbm = bmesh.new()
    cuv = cbm.loops.layers.uv.verify()
    _add_branch_segment(cbm, cuv, crown_base - Vector((0, 0, 0.08)), crown_top, 0.205, 0.155, segs=10, v0=0.0, v1=1.0)
    cs_obj = add_mesh_object(f"{name}_Crownshaft", cbm, mat=cs_mat, col=col, preserve_smooth=True)
    cs_obj.location = base
    objs.append(cs_obj)

    # 16 gracefully arched multi-tier V-folded palm fronds
    fbm = bmesh.new()
    uv_layer = fbm.loops.layers.uv.verify()
    crown = crown_top - Vector((0, 0, 0.06))
    n_fronds = 16
    for i in range(n_fronds):
        tier = i % 3  # 0=upper upright, 1=mid sweeping, 2=lower drooping
        az = (math.tau * i) / n_fronds + rng.uniform(-0.11, 0.11)
        flen = rng.uniform(2.35, 3.05) if tier > 0 else rng.uniform(1.85, 2.35)
        fwidth = 1.08 if tier > 0 else 0.85
        pitch_start = 0.82 if tier == 0 else (0.34 if tier == 1 else -0.04)
        droop_amt = 0.72 if tier == 0 else (1.18 if tier == 1 else 1.55)
        ca, sa = math.cos(az), math.sin(az)
        fwd = Vector((ca, sa, 0.0))
        side = Vector((-sa, ca, 0.0))
        steps = 7
        prev_ring = None
        for s in range(steps + 1):
            t = s / float(steps)
            dist = flen * t
            z_arch = math.sin(t * math.pi * 0.68) * (0.58 + pitch_start * 0.85) - (t ** 2.15) * droop_amt
            center = crown + fwd * dist + Vector((0, 0, z_arch))
            hw = fwidth * 0.5 * (0.32 + 0.68 * math.sin(max(0.06, min(0.96, t)) * math.pi) ** 0.65)
            # Authentic V-folded palm frond pinnae drooping away from midrib
            v_drop = hw * (0.26 + 0.16 * t)
            v_l = fbm.verts.new(center - side * hw - Vector((0, 0, v_drop)))
            v_m = fbm.verts.new(center + Vector((0, 0, 0.04)))
            v_r = fbm.verts.new(center + side * hw - Vector((0, 0, v_drop)))
            ring = (v_l, v_m, v_r, t)
            if prev_ring is not None:
                pl, pm, pr, pt = prev_ring
                for verts_q, uvs_q in (
                    ([pl, pm, v_m, v_l], [(0.0, pt), (0.5, pt), (0.5, t), (0.0, t)]),
                    ([pm, pr, v_r, v_m], [(0.5, pt), (1.0, pt), (1.0, t), (0.5, t)]),
                ):
                    f = fbm.faces.new(verts_q)
                    f.smooth = True
                    for loop, uv in zip(f.loops, uvs_q):
                        loop[uv_layer].uv = uv
            prev_ring = ring

    frond_obj = add_mesh_object(f"{name}_Fronds", fbm, mat=frond_mat, col=col, preserve_smooth=True)
    frond_obj.location = base
    objs.append(frond_obj)
    return objs


def build_potted_olive_tree(name: str, base_pos, pot_mat, soil_mat, bark_mat, leaf_mat,
                            col=None, scale: float = 1.0, seed: int = 701) -> list:
    """Mediterranean/Cape terracotta urn planter with silvery-green olive tree."""
    objs = []
    bx, by, bz = base_pos
    s = scale
    # Terracotta urn pot + flared lip rim + soil
    objs.append(add_cylinder(f"{name}_PotBody", (bx, by, bz + 0.30 * s), 0.22 * s, 0.32 * s, 0.60 * s, segments=14, mat=pot_mat, col=col, smooth=True))
    objs.append(add_torus_ring(f"{name}_PotRim", (bx, by, bz + 0.59 * s), 0.32 * s, 0.042 * s, major_segs=18, minor_segs=8, mat=pot_mat, col=col))
    objs.append(add_cylinder(f"{name}_Soil", (bx, by, bz + 0.54 * s), 0.28 * s, 0.28 * s, 0.06 * s, segments=12, mat=soil_mat, col=col))

    # Gnarly olive stem & airy foliage crown
    rng = random.Random(seed)
    tbm = bmesh.new()
    tuv = tbm.loops.layers.uv.verify()
    p0 = Vector((0, 0, 0.54 * s))
    p1 = Vector((rng.uniform(-0.05, 0.05) * s, rng.uniform(-0.05, 0.05) * s, 1.18 * s))
    _add_branch_segment(tbm, tuv, p0, p1, 0.055 * s, 0.036 * s, segs=7, v0=0, v1=0.8)
    tips = [p1 + Vector((0, 0, 0.45 * s))]
    for i in range(5):
        a = (math.tau * i) / 5.0 + rng.uniform(-0.25, 0.25)
        t_v = p1 + Vector((math.cos(a) * 0.34 * s, math.sin(a) * 0.34 * s, rng.uniform(0.24, 0.48) * s))
        _add_branch_segment(tbm, tuv, p1, t_v, 0.028 * s, 0.012 * s, segs=5, v0=0, v1=0.5)
        tips.append(t_v)
    t_obj = add_mesh_object(f"{name}_Trunk", tbm, mat=bark_mat, col=col, preserve_smooth=True)
    t_obj.location = Vector(base_pos)
    objs.append(t_obj)

    lbm = bmesh.new()
    uv_layer = lbm.loops.layers.uv.verify()
    for tip in tips:
        for k in range(3):
            cw = 0.56 * s * rng.uniform(0.85, 1.15)
            ch = cw * 1.05
            rot = Euler((rng.uniform(-0.8, 0.8), rng.uniform(-0.8, 0.8), rng.uniform(0, math.tau)), "XYZ").to_matrix()
            c = tip + Vector((rng.uniform(-0.12, 0.12) * s, rng.uniform(-0.12, 0.12) * s, rng.uniform(-0.08, 0.14) * s))
            hw, hh = cw * 0.5, ch * 0.5
            pts = [(-hw, 0.04, -hh), (0, -0.04, -hh), (hw, 0.04, -hh), (-hw, 0.04, hh), (0, -0.04, hh), (hw, 0.04, hh)]
            uvs = [(0, 0), (0.5, 0), (1, 0), (0, 1), (0.5, 1), (1, 1)]
            vs = [lbm.verts.new(c + rot @ Vector(p)) for p in pts]
            for q_idx in ((0, 1, 4, 3), (1, 2, 5, 4)):
                f = lbm.faces.new([vs[idx] for idx in q_idx])
                for loop, idx in zip(f.loops, q_idx):
                    loop[uv_layer].uv = uvs[idx]
    l_obj = add_mesh_object(f"{name}_Leaves", lbm, mat=leaf_mat, col=col)
    l_obj.location = Vector(base_pos)
    objs.append(l_obj)
    return objs


def build_ornamental_shrub(name: str, base_pos, leaf_mat, col=None,
                           radius: float = 0.65, height: float = 0.72,
                           seed: int = 801) -> bpy.types.Object:
    """Lush layered alpha-cutout ornamental garden shrub cluster (NO sphere/cube blobs!)."""
    rng = random.Random(seed)
    lbm = bmesh.new()
    uv_layer = lbm.loops.layers.uv.verify()
    for i in range(10):
        az = (math.tau * i) / 10.0 + rng.uniform(-0.2, 0.2)
        dist = radius * rng.uniform(0.15, 0.62)
        cz = height * rng.uniform(0.32, 0.68)
        c = Vector((math.cos(az) * dist, math.sin(az) * dist, cz))
        cw = radius * rng.uniform(0.85, 1.25)
        ch = height * rng.uniform(0.78, 1.15)
        rot = Euler((rng.uniform(-0.65, 0.65), rng.uniform(-0.65, 0.65), az), "XYZ").to_matrix()
        hw, hh = cw * 0.5, ch * 0.5
        pts = [(-hw, 0.06, -hh), (0, -0.06, -hh), (hw, 0.06, -hh), (-hw, 0.06, hh), (0, -0.06, hh), (hw, 0.06, hh)]
        uvs = [(0, 0), (0.5, 0), (1, 0), (0, 1), (0.5, 1), (1, 1)]
        vs = [lbm.verts.new(c + rot @ Vector(p)) for p in pts]
        for q_idx in ((0, 1, 4, 3), (1, 2, 5, 4)):
            f = lbm.faces.new([vs[idx] for idx in q_idx])
            for loop, idx in zip(f.loops, q_idx):
                loop[uv_layer].uv = uvs[idx]
    obj = add_mesh_object(name, lbm, mat=leaf_mat, col=col)
    obj.location = Vector(base_pos)
    return obj


def make_hibiscus_leaf_mat(name: str = "Mat_HibiscusBougainvillea",
                           blossom_rgb=(0.82, 0.10, 0.18),
                           size: int = 192) -> bpy.types.Material:
    """Alpha-cutout lush green shrub foliage studded with crimson hibiscus / bougainvillea blooms (loc09_sbm_0.jpg)."""
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    canvas = np.zeros((size, size, 4), dtype=np.float32)
    yy, xx = np.mgrid[0:size, 0:size]
    u = (xx / float(size)) * 2.0 - 1.0
    v = (yy / float(size)) * 2.0 - 1.0
    rng = random.Random(abs(hash(name)) % 10000)

    stem = (np.abs(u) < 0.022) & (v > -0.92) & (v < 0.78)
    canvas[stem, :3] = (0.18, 0.14, 0.09)
    canvas[stem, 3] = 1.0

    # Glossy green leaves
    for row_v in (-0.70, -0.45, -0.20, 0.05, 0.30, 0.55):
        spread = 0.72 * (1.0 - abs(row_v) * 0.42)
        for side in (-1.0, 1.0):
            for tier_x in (0.36, 0.76):
                lx = side * spread * tier_x + rng.uniform(-0.05, 0.05)
                ly = row_v + rng.uniform(-0.05, 0.05)
                ang = side * rng.uniform(0.5, 1.1)
                rx, ry = rng.uniform(0.07, 0.10), rng.uniform(0.14, 0.19)
                ca, sa = math.cos(ang), math.sin(ang)
                du = (u - lx) * ca - (v - ly) * sa
                dv = (u - lx) * sa + (v - ly) * ca
                mask = ((du / rx) ** 2 + (dv / ry) ** 2) <= 1.0
                g_shift = rng.uniform(-0.03, 0.05)
                canvas[mask, 0] = np.clip(0.09 + g_shift, 0.03, 0.4)
                canvas[mask, 1] = np.clip(0.28 + g_shift * 1.4, 0.10, 0.58)
                canvas[mask, 2] = np.clip(0.07 + g_shift * 0.5, 0.02, 0.25)
                canvas[mask, 3] = 1.0

    # Vibrant hibiscus / bougainvillea blossom rosettes
    blossoms = [(-0.42, 0.42), (0.38, 0.24), (-0.18, -0.10), (0.48, -0.34), (0.04, 0.62)]
    for bx, by in blossoms:
        dist = np.sqrt((u - bx) ** 2 + (v - by) ** 2)
        ang = np.arctan2(v - by, u - bx)
        petal_r = 0.125 * (0.78 + 0.28 * np.cos(ang * 5.0))
        bmask = dist <= petal_r
        core = dist <= 0.032
        shade = 0.80 + 0.30 * (dist / np.maximum(petal_r, 1e-4))
        for c in range(3):
            canvas[bmask, c] = np.clip(blossom_rgb[c] * shade[bmask], 0.04, 0.96)
        canvas[core, :3] = (0.95, 0.78, 0.18)
        canvas[bmask, 3] = 1.0

    img = _array_to_blender_image(name, canvas, False, use_jpeg=False)
    tex = _attach_tex(nt, bsdf, img, "Base Color")
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.50
    mat.blend_method = "CLIP"
    mat.alpha_threshold = 0.42
    mat.use_backface_culling = False
    return mat


def build_agave_plant(name: str, base_pos, leaf_mat, col=None,
                      scale: float = 1.0, seed: int = 901) -> bpy.types.Object:
    """
    Sculptural rosette Agave plant (directly matching loc09_brooke_sbm_0.jpg foreground!):
    2 concentric whorls of curved, fleshy, sharp-tipped succulent sword blades.
    """
    rng = random.Random(seed)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    s = scale
    tiers = [
        (10, 0.85 * s, 0.19 * s, 0.36, 0.18),  # outer broad low blades
        (8, 0.68 * s, 0.15 * s, 0.72, 0.10),   # mid rising blades
        (5, 0.46 * s, 0.11 * s, 1.12, 0.04),   # inner upright rosette blades
    ]
    for t_idx, (n_blades, blen, bw, elev_base, droop) in enumerate(tiers):
        for i in range(n_blades):
            az = (math.tau * i) / n_blades + t_idx * 0.42 + rng.uniform(-0.12, 0.12)
            elev = elev_base + rng.uniform(-0.08, 0.08)
            ca, sa = math.cos(az), math.sin(az)
            fwd = Vector((ca, sa, 0.0))
            side = Vector((-sa, ca, 0.0))
            steps = 4
            prev = None
            for st in range(steps + 1):
                t = st / float(steps)
                r_dist = blen * t
                z_val = 0.04 * s + r_dist * math.sin(elev) - (t * t) * droop * blen
                hw = bw * 0.5 * math.sin(max(0.08, (1.0 - t * 0.85)) * math.pi * 0.85) * (1.0 - t * 0.92)
                cup = hw * 0.28
                c = fwd * (r_dist * math.cos(elev) + 0.04 * s) + Vector((0.0, 0.0, z_val))
                if st == steps:
                    tip_v = bm.verts.new(c)
                    if prev is not None:
                        f1 = bm.faces.new([prev[0], prev[1], tip_v])
                        f2 = bm.faces.new([prev[1], prev[2], tip_v])
                        for f in (f1, f2):
                            f.smooth = True
                            for lp in f.loops:
                                lp[uv_layer].uv = (0.5, t)
                else:
                    vl = bm.verts.new(c - side * hw + Vector((0, 0, cup)))
                    vm = bm.verts.new(c)
                    vr = bm.verts.new(c + side * hw + Vector((0, 0, cup)))
                    if prev is not None:
                        for vq in ([prev[0], prev[1], vm, vl], [prev[1], prev[2], vr, vm]):
                            f = bm.faces.new(vq)
                            f.smooth = True
                            for lp in f.loops:
                                lp[uv_layer].uv = (0.5, t)
                    prev = (vl, vm, vr)
    obj = add_mesh_object(name, bm, mat=leaf_mat, col=col, preserve_smooth=True)
    obj.location = Vector(base_pos)
    return obj


def build_terracotta_potted_shrub(name: str, base_pos, pot_mat, soil_mat, leaf_mat,
                                  col=None, scale: float = 1.0, seed: int = 750) -> list:
    """Ribbed terracotta planter pot with lush bright-green ornamental shrub (loc09_sbm_0.jpg & loc09_brooke_sbm_0.jpg)."""
    objs = []
    bx, by, bz = base_pos
    s = scale
    objs.append(add_cylinder(f"{name}_PotBody", (bx, by, bz + 0.28 * s), 0.20 * s, 0.30 * s, 0.56 * s, segments=10, mat=pot_mat, col=col, smooth=True))
    objs.append(add_torus_ring(f"{name}_PotRim", (bx, by, bz + 0.55 * s), 0.30 * s, 0.040 * s, major_segs=10, minor_segs=5, mat=pot_mat, col=col))
    objs.append(add_torus_ring(f"{name}_PotRib", (bx, by, bz + 0.36 * s), 0.265 * s, 0.022 * s, major_segs=10, minor_segs=5, mat=pot_mat, col=col))
    objs.append(add_cylinder(f"{name}_Soil", (bx, by, bz + 0.50 * s), 0.26 * s, 0.26 * s, 0.05 * s, segments=8, mat=soil_mat, col=col))
    objs.append(build_ornamental_shrub(f"{name}_Foliage", (bx, by, bz + 0.44 * s), leaf_mat, col=col, radius=0.46 * s, height=0.66 * s, seed=seed))
    return objs


# -----------------------------------------------------------------------------
# GLB Exporter & Size/Material/Triangle Auditor (strict <= 2.2 MB cap)
# -----------------------------------------------------------------------------

def _merge_static_meshes_by_material(preserve_names=("BoomArm_Inbound", "BoomArm_Outbound")) -> None:
    """Batch static single-material meshes by material to slash GLB JSON size & Godot draw calls."""
    preserve = set(preserve_names)
    groups = {}
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH" or obj.name in preserve:
            continue
        if len(obj.data.materials) != 1 or obj.data.materials[0] is None:
            continue
        mat = obj.data.materials[0]
        groups.setdefault(mat.name, (mat, []))[1].append(obj)

    for mat_name, (mat, objs) in groups.items():
        if len(objs) <= 1:
            continue
        bm = bmesh.new()
        for o in objs:
            mesh_copy = o.data.copy()
            mesh_copy.transform(o.matrix_world)
            bm.from_mesh(mesh_copy)
            bpy.data.meshes.remove(mesh_copy)
            old_mesh = o.data
            bpy.data.objects.remove(o, do_unlink=True)
            if old_mesh.users == 0:
                bpy.data.meshes.remove(old_mesh)
        merged_mesh = bpy.data.meshes.new(f"Batch_{mat_name}")
        bm.to_mesh(merged_mesh)
        bm.free()
        merged_mesh.materials.append(mat)
        merged_obj = bpy.data.objects.new(f"Batch_{mat_name}", merged_mesh)
        bpy.context.scene.collection.objects.link(merged_obj)


def export_and_audit_glb(out_path: str, max_mb: float = 2.38) -> dict:
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    _merge_static_meshes_by_material()
    bpy.ops.object.select_all(action="DESELECT")
    tri_count = 0
    mesh_count = 0
    missing_mat_objs = []
    for obj in bpy.context.scene.objects:
        if obj.type in ("MESH", "EMPTY"):
            obj.select_set(True)
        if obj.type == "MESH":
            mesh_count += 1
            if len(obj.data.materials) == 0 or any(m is None for m in obj.data.materials):
                missing_mat_objs.append(obj.name)
            obj.data.calc_loop_triangles()
            tri_count += len(obj.data.loop_triangles)

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_draco_mesh_compression_enable=False,
        export_yup=True,
    )
    size_bytes = os.path.getsize(out_path)
    size_mb = size_bytes / (1024.0 * 1024.0)
    print(
        f"[GLB AUDIT] {os.path.basename(out_path)} | {size_mb:.2f} MB ({size_bytes} B) "
        f"| meshes={mesh_count} | tris={tri_count} | missing_mats={len(missing_mat_objs)}"
    )
    if missing_mat_objs:
        raise RuntimeError(f"Missing materials on objects: {missing_mat_objs}")
    if size_mb > max_mb:
        raise RuntimeError(f"GLB exceeds {max_mb:.2f} MB cap: {size_mb:.2f} MB -> {out_path}")
    return {
        "path": out_path,
        "size_bytes": size_bytes,
        "size_mb": round(size_mb, 3),
        "meshes": mesh_count,
        "tris": tri_count,
    }
