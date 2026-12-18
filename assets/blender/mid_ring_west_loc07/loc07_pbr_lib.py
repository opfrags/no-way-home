"""
LOC-07 Mid-Ring West (ZoneRoot_MidRingWest) — Shared Blender 4.3 Photogrammetry PBR Library (v3)
------------------------------------------------------------------------------------------------
Upgrades v2 -> v3 for real-life AAA photogrammetry & ArchViz realism:
  - Real CC0 PolyHaven scanned photogrammetry PBR maps from `assets/textures/pbr_fp07/`
    (brick_red, concrete_raw, plaster_stucco, roof_terracotta, roof_brown_tile, asphalt_worn,
     pavers_interlock, wood_parquet, wood_weathered, bark_furrowed, stone_ashlar, grass_lawn,
     corrugated_metal, fabric_upholstery) cached at compact 384px albedo / 256px normal / 128px
    roughness JPEGs so every GLB stays crisp AND strictly <= 2.38 MB!
  - Pixel-accurate color grading baked into cached JPEGs (so BOTH Cycles and Godot 4.3 render
    exact sunlit Harare ivory plaster, warm Rhodesian teak parquet, buff raw concrete, etc.).
  - Post-GLB-export Cycles Ambient Occlusion injection (`ShaderNodeAmbientOcclusion`, dist=0.7m)
    grounding architectural crevices without breaking glTF 2.0 export.
  - Natural feathery botanical foliage sprig cards + translucent Subsurface Weight = 0.25
    (killing the clunky starfish leaves!).
  - Real Southern African HDRI skies (`harare_afternoon.hdr`, `harare_golden.hdr`) + AgX Medium
    High Contrast + CompositorNodeGlare (FOG_GLOW) + physical camera DoF (f/5.6 - f/7.1).
"""

import math
import os
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Matrix, Euler

REPO_ROOT = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "..", "..")
)
PBR_ROOT = os.path.join(REPO_ROOT, "assets", "textures", "pbr")
PBR_FP07_ROOT = os.path.join(REPO_ROOT, "assets", "textures", "pbr_fp07")
OUT_MODEL_DIR = os.path.join(REPO_ROOT, "assets", "models", "mid_ring_west_loc07")
TEX_CACHE_DIR = "/tmp/loc07_pbr_tex_cache_v3"
PREVIEW_DIR = "/home/sprite/.gemini/antigravity-cli/brain/9af26cd0-32b4-47de-877f-a17744a102e2/scratch/loc07_v3_previews"
HDRI_DIR = "/home/sprite/.gemini/antigravity-cli/brain/9af26cd0-32b4-47de-877f-a17744a102e2/scratch/hdri_fp07"
FONT_BOLD_PATH = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

os.makedirs(OUT_MODEL_DIR, exist_ok=True)
os.makedirs(TEX_CACHE_DIR, exist_ok=True)
os.makedirs(PREVIEW_DIR, exist_ok=True)


# ---------------------------------------------------------------------------
# Scene & Mesh Utilities
# ---------------------------------------------------------------------------

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    col = bpy.data.collections.new("LOC07_Asset")
    scene.collection.children.link(col)
    return col


def link_obj(obj, col):
    if obj.name not in col.objects:
        col.objects.link(obj)
    return obj


def set_planar_top_uvs(bm, x0, x1, y0, y1):
    """Maps world XY inside [x0..x1] x [y0..y1] cleanly to [0..1] x [0..1] UVs."""
    uv_layer = bm.loops.layers.uv.verify()
    dx = max(1e-5, x1 - x0)
    dy = max(1e-5, y1 - y0)
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            u = (co.x - x0) / dx
            v = (co.y - y0) / dy
            loop[uv_layer].uv = (max(0.0, min(1.0, u)), max(0.0, min(1.0, v)))


def set_box_uvs(bm, scale=0.35):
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


def finalize_bmesh(
    bm,
    name,
    mat,
    col,
    uv_scale=0.35,
    smooth=False,
    bevel_width=0.0,
    bevel_segments=1,
    preserve_uvs=False,
):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel_width > 0.0 and len(bm.edges) > 0 and len(bm.verts) <= 180:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=bevel_width,
            segments=bevel_segments,
            affect="EDGES",
            clamp_overlap=True,
        )
    if not preserve_uvs:
        set_box_uvs(bm, scale=uv_scale)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    if mat is not None:
        obj.data.materials.append(mat)
    link_obj(obj, col)
    return obj


def add_box(bm, center, size, rot_euler=None):
    mat = Matrix.Translation(Vector(center))
    if rot_euler is not None:
        mat = mat @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    sx, sy, sz = size
    scale_m = Matrix.Diagonal((sx, sy, sz, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat @ scale_m)


def add_cylinder(bm, center, radius, depth, segments=14, rot_euler=None, cap_ends=True):
    mat = Matrix.Translation(Vector(center))
    if rot_euler is not None:
        mat = mat @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=depth,
        matrix=mat,
    )


def add_cone(bm, center, r1, r2, depth, segments=14, rot_euler=None, cap_ends=True):
    mat = Matrix.Translation(Vector(center))
    if rot_euler is not None:
        mat = mat @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=r1,
        radius2=r2,
        depth=depth,
        matrix=mat,
    )


def add_uv_sphere(bm, center, scale_xyz=(1.0, 1.0, 1.0), u_segs=14, v_segs=10, rot_euler=None):
    mat = Matrix.Translation(Vector(center))
    if rot_euler is not None:
        mat = mat @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    scale_m = Matrix.Diagonal((scale_xyz[0], scale_xyz[1], scale_xyz[2], 1.0))
    bmesh.ops.create_uvsphere(
        bm,
        u_segments=u_segs,
        v_segments=v_segs,
        radius=1.0,
        matrix=mat @ scale_m,
    )


def add_rounded_box(bm, center, size, bevel=0.05, segments=2, rot_euler=None):
    """Adds an individually beveled soft/rounded box into an existing bmesh."""
    tmp = bmesh.new()
    sx, sy, sz = size
    bmesh.ops.create_cube(tmp, size=1.0, matrix=Matrix.Diagonal((sx, sy, sz, 1.0)))
    if bevel >= 0.008 and max(sx, sy, sz) >= 0.12:
        bmesh.ops.bevel(
            tmp,
            geom=list(tmp.edges),
            offset=min(bevel, min(sx, sy, sz) * 0.42),
            segments=min(segments, 2),
            affect="EDGES",
            clamp_overlap=True,
        )
    xform = Matrix.Translation(Vector(center))
    if rot_euler is not None:
        xform = xform @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    vmap = {}
    for v in tmp.verts:
        vmap[v] = bm.verts.new(xform @ v.co)
    for f in tmp.faces:
        try:
            bm.faces.new([vmap[v] for v in f.verts])
        except ValueError:
            pass
    tmp.free()


def add_torus_ring(bm, center, major_r, minor_r, major_segs=28, minor_segs=10, rot_euler=None):
    xform = Matrix.Translation(Vector(center))
    if rot_euler is not None:
        xform = xform @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    rings = []
    for i in range(major_segs):
        phi = (i / float(major_segs)) * math.tau
        cp, sp = math.cos(phi), math.sin(phi)
        ring = []
        for j in range(minor_segs):
            theta = (j / float(minor_segs)) * math.tau
            ct, st = math.cos(theta), math.sin(theta)
            r = major_r + minor_r * ct
            pt = Vector((r * cp, r * sp, minor_r * st))
            ring.append(bm.verts.new(xform @ pt))
        rings.append(ring)
    for i in range(major_segs):
        r0 = rings[i]
        r1 = rings[(i + 1) % major_segs]
        for j in range(minor_segs):
            jn = (j + 1) % minor_segs
            bm.faces.new((r0[j], r1[j], r1[jn], r0[jn]))


def add_arch_spandrel(bm, cx, cy, z_spring, span_w, arch_r, wall_thick, spandrel_top_z, axis="X", segs=12):
    half_w = span_w * 0.5
    ht = wall_thick * 0.5
    arc_pts = []
    for i in range(segs + 1):
        ang = math.pi - (math.pi * i / segs)
        ax = math.cos(ang) * arch_r
        az = z_spring + math.sin(ang) * arch_r
        arc_pts.append((ax, az))

    for i in range(segs):
        x0, z0 = arc_pts[i]
        x1, z1 = arc_pts[i + 1]
        if axis == "X":
            pts_f = [
                (cx + x0, cy - ht, z0), (cx + x1, cy - ht, z1),
                (cx + x1, cy - ht, spandrel_top_z), (cx + x0, cy - ht, spandrel_top_z),
            ]
            pts_b = [
                (cx + x0, cy + ht, z0), (cx + x1, cy + ht, z1),
                (cx + x1, cy + ht, spandrel_top_z), (cx + x0, cy + ht, spandrel_top_z),
            ]
        else:
            pts_f = [
                (cx - ht, cy + x0, z0), (cx - ht, cy + x1, z1),
                (cx - ht, cy + x1, spandrel_top_z), (cx - ht, cy + x0, spandrel_top_z),
            ]
            pts_b = [
                (cx + ht, cy + x0, z0), (cx + ht, cy + x1, z1),
                (cx + ht, cy + x1, spandrel_top_z), (cx + ht, cy + x0, spandrel_top_z),
            ]
        vf = [bm.verts.new(p) for p in pts_f]
        vb = [bm.verts.new(p) for p in pts_b]
        bm.faces.new((vf[0], vf[1], vf[2], vf[3]))
        bm.faces.new((vb[3], vb[2], vb[1], vb[0]))
        bm.faces.new((vf[0], vb[0], vb[1], vf[1]))
        bm.faces.new((vf[3], vf[2], vb[2], vb[3]))

    side_w = half_w - arch_r
    if side_w > 0.02:
        h = spandrel_top_z - z_spring
        for s in (-1.0, 1.0):
            off = s * (arch_r + side_w * 0.5)
            if axis == "X":
                add_box(bm, (cx + off, cy, z_spring + h * 0.5), (side_w, wall_thick, h))
            else:
                add_box(bm, (cx, cy + off, z_spring + h * 0.5), (wall_thick, side_w, h))


# ---------------------------------------------------------------------------
# Slope-Aligned UV Roof Builders
# ---------------------------------------------------------------------------

def _assign_slope_uv_face(face, uv_layer, u_scale=0.45, v_scale=0.45):
    n = face.normal.normalized()
    up = Vector((0.0, 0.0, 1.0))
    horiz = up.cross(n)
    if horiz.length < 1e-4:
        u_axis = Vector((1.0, 0.0, 0.0))
        v_axis = Vector((0.0, 1.0, 0.0))
    else:
        u_axis = horiz.normalized()
        v_axis = n.cross(u_axis).normalized()
        if v_axis.z < 0.0:
            v_axis = -v_axis
            u_axis = -u_axis
    for loop in face.loops:
        co = loop.vert.co
        loop[uv_layer].uv = (co.dot(u_axis) * u_scale, co.dot(v_axis) * v_scale)


def add_pitched_roof_hip_uv(bm, cx, cy, z_base, width, depth, ridge_h, overhang=0.50, uv_scale=0.48, ridge_bm=None):
    uv_layer = bm.loops.layers.uv.verify()
    w2 = width * 0.5 + overhang
    d2 = depth * 0.5 + overhang
    if w2 >= d2:
        rx = max(0.20, w2 - d2 * 0.72)
        p0 = Vector((cx - w2, cy - d2, z_base))
        p1 = Vector((cx + w2, cy - d2, z_base))
        p2 = Vector((cx + w2, cy + d2, z_base))
        p3 = Vector((cx - w2, cy + d2, z_base))
        pr0 = Vector((cx - rx, cy, z_base + ridge_h))
        pr1 = Vector((cx + rx, cy, z_base + ridge_h))
        v0, v1, v2, v3 = [bm.verts.new(p) for p in (p0, p1, p2, p3)]
        r0, r1 = bm.verts.new(pr0), bm.verts.new(pr1)
        faces = [
            bm.faces.new((v0, v1, r1, r0)),
            bm.faces.new((v2, v3, r0, r1)),
            bm.faces.new((v1, v2, r1)),
            bm.faces.new((v3, v0, r0)),
            bm.faces.new((v3, v2, v1, v0)),
        ]
        hip_edges = [(p0, pr0), (p3, pr0), (p1, pr1), (p2, pr1), (pr0, pr1)]
    else:
        ry = max(0.20, d2 - w2 * 0.72)
        p0 = Vector((cx - w2, cy - d2, z_base))
        p1 = Vector((cx + w2, cy - d2, z_base))
        p2 = Vector((cx + w2, cy + d2, z_base))
        p3 = Vector((cx - w2, cy + d2, z_base))
        pr0 = Vector((cx, cy - ry, z_base + ridge_h))
        pr1 = Vector((cx, cy + ry, z_base + ridge_h))
        v0, v1, v2, v3 = [bm.verts.new(p) for p in (p0, p1, p2, p3)]
        r0, r1 = bm.verts.new(pr0), bm.verts.new(pr1)
        faces = [
            bm.faces.new((v1, v2, r1, r0)),
            bm.faces.new((v3, v0, r0, r1)),
            bm.faces.new((v0, v1, r0)),
            bm.faces.new((v2, v3, r1)),
            bm.faces.new((v3, v2, v1, v0)),
        ]
        hip_edges = [(p0, pr0), (p1, pr0), (p2, pr1), (p3, pr1), (pr0, pr1)]

    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for f in faces:
        _assign_slope_uv_face(f, uv_layer, u_scale=uv_scale, v_scale=uv_scale)

    if ridge_bm is not None:
        for a, b in hip_edges:
            add_beam_between(ridge_bm, a + Vector((0, 0, 0.04)), b + Vector((0, 0, 0.04)), 0.11, 0.11, segments=8)


def add_sloped_awning_uv(bm, center, width, slope_depth, thickness, pitch_rad, uv_scale=0.48):
    uv_layer = bm.loops.layers.uv.verify()
    tmp = bmesh.new()
    add_box(tmp, center, (width, slope_depth, thickness), rot_euler=(pitch_rad, 0.0, 0.0))
    vmap = {v: bm.verts.new(v.co) for v in tmp.verts}
    new_faces = []
    for f in tmp.faces:
        nf = bm.faces.new([vmap[v] for v in f.verts])
        new_faces.append(nf)
    tmp.free()
    bmesh.ops.recalc_face_normals(bm, faces=new_faces)
    for f in new_faces:
        _assign_slope_uv_face(f, uv_layer, u_scale=uv_scale, v_scale=uv_scale)


def add_flared_octagonal_roof_uv(bm, cx, cy, z_base, profile_rings, sides=8, uv_scale=0.52, ridge_bm=None):
    uv_layer = bm.loops.layers.uv.verify()
    ring_verts = []
    ring_pts = []
    for rad, z_off in profile_rings:
        if rad <= 0.02:
            pt = Vector((cx, cy, z_base + z_off))
            ring_verts.append([bm.verts.new(pt)])
            ring_pts.append([pt])
        else:
            rv = []
            rp = []
            for i in range(sides):
                ang = (i / float(sides)) * math.tau + math.pi / float(sides)
                pt = Vector((cx + math.cos(ang) * rad, cy + math.sin(ang) * rad, z_base + z_off))
                rv.append(bm.verts.new(pt))
                rp.append(pt)
            ring_verts.append(rv)
            ring_pts.append(rp)

    faces = []
    for r_i in range(len(ring_verts) - 1):
        low = ring_verts[r_i]
        high = ring_verts[r_i + 1]
        if len(high) == 1:
            apex = high[0]
            for i in range(sides):
                inext = (i + 1) % sides
                faces.append(bm.faces.new((low[i], low[inext], apex)))
        else:
            for i in range(sides):
                inext = (i + 1) % sides
                faces.append(bm.faces.new((low[i], low[inext], high[inext], high[i])))

    if len(ring_verts[0]) == sides:
        faces.append(bm.faces.new(list(reversed(ring_verts[0]))))

    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for f in faces:
        _assign_slope_uv_face(f, uv_layer, u_scale=uv_scale, v_scale=uv_scale)

    if ridge_bm is not None:
        for i in range(sides):
            for r_i in range(len(ring_pts) - 1):
                p0 = ring_pts[r_i][i]
                p1 = ring_pts[r_i + 1][0] if len(ring_pts[r_i + 1]) == 1 else ring_pts[r_i + 1][i]
                add_beam_between(ridge_bm, p0 + Vector((0, 0, 0.03)), p1 + Vector((0, 0, 0.03)), 0.075, 0.065, segments=6)


def add_beam_between(bm, p0, p1, r0, r1, segments=8):
    v0 = Vector(p0)
    v1 = Vector(p1)
    diff = v1 - v0
    length = diff.length
    if length < 1e-4:
        return
    mid = (v0 + v1) * 0.5
    quat = Vector((0.0, 0.0, 1.0)).rotation_difference(diff.normalized())
    add_cone(bm, mid, r0, r1, length, segments=segments, rot_euler=quat.to_euler(), cap_ends=True)


# ---------------------------------------------------------------------------
# Color-Faithful JPEG / PNG Texture Caching & Pixel-Accurate Grading
# ---------------------------------------------------------------------------

def _save_raw_image(img, dst_path, fmt="JPEG", quality=76):
    scene = bpy.context.scene
    old_vt = scene.view_settings.view_transform
    old_look = scene.view_settings.look
    old_exp = scene.view_settings.exposure
    old_fmt = scene.render.image_settings.file_format
    old_q = scene.render.image_settings.quality
    old_mode = scene.render.image_settings.color_mode

    scene.view_settings.view_transform = "Raw"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0
    scene.render.image_settings.file_format = fmt
    if fmt == "JPEG":
        scene.render.image_settings.quality = quality
        scene.render.image_settings.color_mode = "RGB"
    else:
        scene.render.image_settings.color_mode = "RGBA"

    img.update()
    img.save_render(dst_path, scene=scene)

    scene.view_settings.view_transform = old_vt
    try:
        scene.view_settings.look = old_look
    except Exception:
        pass
    scene.view_settings.exposure = old_exp
    scene.render.image_settings.file_format = old_fmt
    scene.render.image_settings.quality = old_q
    scene.render.image_settings.color_mode = old_mode


def save_np_jpg(rgb_01, cache_key, quality=72):
    """Saves an HxWx3 float32 [0..1] array (top-to-bottom) as a compact raw-faithful JPEG."""
    quality = min(quality, 78)
    if rgb_01.shape[0] >= 512:
        rgb_01 = rgb_01[::2, ::2, :]
    dst_path = os.path.join(TEX_CACHE_DIR, f"{cache_key}_{rgb_01.shape[0]}_q{quality}.jpg")
    if os.path.exists(dst_path):
        return dst_path
    h, w, _ = rgb_01.shape
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(rgb_01, 0.0, 1.0)
    rgba_flip = np.flipud(rgba).copy()

    img = bpy.data.images.new(f"tmp_{cache_key}", width=w, height=h, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(rgba_flip.ravel())
    _save_raw_image(img, dst_path, fmt="JPEG", quality=quality)
    bpy.data.images.remove(img)
    return dst_path


def save_np_png_rgba(rgba_01, cache_key):
    """Saves an HxWx4 float32 [0..1] array (top-to-bottom) as RGBA PNG."""
    dst_path = os.path.join(TEX_CACHE_DIR, f"{cache_key}.png")
    if os.path.exists(dst_path):
        return dst_path
    h, w, _ = rgba_01.shape
    rgba_flip = np.flipud(np.clip(rgba_01, 0.0, 1.0)).astype(np.float32).copy()
    img = bpy.data.images.new(f"tmp_{cache_key}", width=w, height=h, alpha=True)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(rgba_flip.ravel())
    _save_raw_image(img, dst_path, fmt="PNG")
    bpy.data.images.remove(img)
    return dst_path


def _get_cached_jpg(
    src_path,
    max_dim=384,
    quality=74,
    grade_key="raw",
    lift=0.0,
    gain=1.0,
    tint=(1.0, 1.0, 1.0),
    target_mean=None,
    detail_strength=1.0,
    clamp_range=(0.0, 1.0),
):
    """
    Loads any real photogrammetry texture (from pbr_fp07 or repo pbr), downsamples to `max_dim`,
    optionally applies pixel-accurate color grading (baked cleanly into the cached JPEG so BOTH
    Cycles AND Godot 4.3 render identical calibrated colors!), and caches to TEX_CACHE_DIR.
    """
    if not src_path or not os.path.exists(src_path):
        return None
    rel_key = os.path.relpath(src_path, REPO_ROOT).replace("/", "_").replace("\\", "_")
    base_key = os.path.splitext(rel_key)[0]
    dst_path = os.path.join(TEX_CACHE_DIR, f"{base_key}_{grade_key}_{max_dim}_q{quality}.jpg")
    if os.path.exists(dst_path):
        return dst_path

    img = bpy.data.images.load(src_path, check_existing=False)
    img.colorspace_settings.name = "Non-Color"
    w, h = img.size[0], img.size[1]
    if w > max_dim or h > max_dim:
        scale = max_dim / float(max(w, h))
        img.scale(max(16, int(round(w * scale))), max(16, int(round(h * scale))))
        w, h = img.size[0], img.size[1]

    needs_grade = (
        lift != 0.0
        or gain != 1.0
        or tint != (1.0, 1.0, 1.0)
        or target_mean is not None
        or detail_strength != 1.0
        or clamp_range != (0.0, 1.0)
    )
    if needs_grade:
        px = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        arr = px.reshape((h, w, 4))
        rgb = arr[:, :, :3]
        if target_mean is not None:
            # Recenter texture around target_mean RGB while preserving scanned micro-variation!
            cur_mean = np.mean(rgb, axis=(0, 1), keepdims=True)
            tm = np.array(target_mean, dtype=np.float32).reshape((1, 1, 3))
            rgb = tm + (rgb - cur_mean) * float(detail_strength)
        else:
            if detail_strength != 1.0:
                cur_mean = np.mean(rgb, axis=(0, 1), keepdims=True)
                rgb = cur_mean + (rgb - cur_mean) * float(detail_strength)
            rgb = rgb * float(gain) + float(lift)
        if tint != (1.0, 1.0, 1.0):
            rgb = rgb * np.array(tint, dtype=np.float32).reshape((1, 1, 3))
        arr[:, :, :3] = np.clip(rgb, clamp_range[0], clamp_range[1])
        arr[:, :, 3] = 1.0
        img.pixels.foreach_set(arr.ravel())

    _save_raw_image(img, dst_path, fmt="JPEG", quality=quality)
    bpy.data.images.remove(img)
    return dst_path


# ---------------------------------------------------------------------------
# Fast Pure-NumPy Seamless Noise & Height-to-Normal Utilities
# ---------------------------------------------------------------------------

def tileable_noise(size, octaves, seed=42, aniso_x=1.0, aniso_y=1.0):
    rng = np.random.default_rng(seed)
    out = np.zeros((size, size), dtype=np.float32)
    total_w = 0.0
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    u = xx / float(size)
    v = yy / float(size)
    for freq, weight in octaves:
        fx = max(2, int(round(freq * aniso_x)))
        fy = max(2, int(round(freq * aniso_y)))
        grid = rng.uniform(0.0, 1.0, size=(fy, fx)).astype(np.float32)
        gx = u * fx
        gy = v * fy
        x0 = np.floor(gx).astype(np.int32) % fx
        y0 = np.floor(gy).astype(np.int32) % fy
        x1 = (x0 + 1) % fx
        y1 = (y0 + 1) % fy
        tx = gx - np.floor(gx)
        ty = gy - np.floor(gy)
        tx = tx * tx * (3.0 - 2.0 * tx)
        ty = ty * ty * (3.0 - 2.0 * ty)
        c00 = grid[y0, x0]
        c10 = grid[y0, x1]
        c01 = grid[y1, x0]
        c11 = grid[y1, x1]
        val = (c00 * (1.0 - tx) + c10 * tx) * (1.0 - ty) + (c01 * (1.0 - tx) + c11 * tx) * ty
        out += val * weight
        total_w += weight
    if total_w > 0.0:
        out /= total_w
    return out


def height_to_normal(height_2d, strength=4.0):
    dx = (np.roll(height_2d, -1, axis=1) - np.roll(height_2d, 1, axis=1)) * 0.5
    dy = (np.roll(height_2d, -1, axis=0) - np.roll(height_2d, 1, axis=0)) * 0.5
    nx = -dx * strength
    ny = dy * strength
    nz = np.ones_like(height_2d, dtype=np.float32)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nrm = np.stack((nx * inv_len * 0.5 + 0.5, ny * inv_len * 0.5 + 0.5, nz * inv_len * 0.5 + 0.5), axis=-1)
    return np.clip(nrm, 0.0, 1.0).astype(np.float32)


def _build_textured_pbr_mat(
    name,
    albedo_path,
    normal_path=None,
    rough_path=None,
    tint=(1.0, 1.0, 1.0),
    base_rough=0.65,
    normal_strength=0.95,
    metallic=0.0,
    specular_ior=0.5,
    emit_from_albedo=0.0,
    uv_repeat=(1.0, 1.0),
    coat_weight=0.0,
    coat_rough=0.15,
):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = base_rough
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular_ior
    if coat_weight > 0.0 and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
        if "Coat Roughness" in bsdf.inputs:
            bsdf.inputs["Coat Roughness"].default_value = coat_rough
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    mapping_out = None
    if uv_repeat != (1.0, 1.0):
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (uv_repeat[0], uv_repeat[1], 1.0)
        nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
        mapping_out = mp.outputs["Vector"]

    if albedo_path:
        tex_a = nt.nodes.new("ShaderNodeTexImage")
        tex_a.image = bpy.data.images.load(albedo_path, check_existing=True)
        tex_a.image.colorspace_settings.name = "sRGB"
        if mapping_out:
            nt.links.new(mapping_out, tex_a.inputs["Vector"])
        if tint != (1.0, 1.0, 1.0):
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs[7].default_value = (tint[0], tint[1], tint[2], 1.0)
            nt.links.new(tex_a.outputs["Color"], mix.inputs[6])
            nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
        else:
            nt.links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])
        if emit_from_albedo > 0.0:
            nt.links.new(tex_a.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emit_from_albedo
    else:
        bsdf.inputs["Base Color"].default_value = (tint[0], tint[1], tint[2], 1.0)

    if normal_path:
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.image = bpy.data.images.load(normal_path, check_existing=True)
        tex_n.image.colorspace_settings.name = "Non-Color"
        if mapping_out:
            nt.links.new(mapping_out, tex_n.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if rough_path:
        tex_r = nt.nodes.new("ShaderNodeTexImage")
        tex_r.image = bpy.data.images.load(rough_path, check_existing=True)
        tex_r.image.colorspace_settings.name = "Non-Color"
        if mapping_out:
            nt.links.new(mapping_out, tex_r.inputs["Vector"])
        nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    return mat


# ---------------------------------------------------------------------------
# REAL PolyHaven CC0 Photogrammetry PBR Loader (assets/textures/pbr_fp07/)
# ---------------------------------------------------------------------------

def make_fp07_pbr_material(
    name,
    folder_name,
    albedo_dim=384,
    normal_dim=256,
    rough_dim=128,
    include_roughness=True,
    grade_key="std",
    lift=0.0,
    gain=1.0,
    tint=(1.0, 1.0, 1.0),
    target_mean=None,
    detail_strength=1.0,
    rough_gain=1.0,
    rough_lift=0.0,
    rough_clamp=(0.08, 0.96),
    base_rough=0.68,
    normal_strength=0.90,
    metallic=0.0,
    specular_ior=0.5,
    uv_repeat=(1.0, 1.0),
    coat_weight=0.0,
    coat_rough=0.15,
    solid_albedo_rgb=None,
):
    """
    Creates a real scanned PolyHaven photogrammetry PBR material from `assets/textures/pbr_fp07/<folder_name>/`
    at compact GLB-safe cached resolutions (default 384px albedo / 256px normal / 128px roughness).
    """
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    folder = os.path.join(PBR_FP07_ROOT, folder_name)
    alb_file = os.path.join(folder, "albedo.jpg")
    nrm_file = os.path.join(folder, "normal.jpg")
    rgh_file = os.path.join(folder, "roughness.jpg")

    alb_src = None
    mat_tint = (1.0, 1.0, 1.0)
    if solid_albedo_rgb is not None:
        mat_tint = solid_albedo_rgb
    elif os.path.exists(alb_file):
        alb_src = _get_cached_jpg(
            alb_file,
            max_dim=albedo_dim,
            quality=72,
            grade_key=grade_key,
            lift=lift,
            gain=gain,
            tint=tint,
            target_mean=target_mean,
            detail_strength=detail_strength,
            clamp_range=(0.02, 0.98),
        )

    nrm_src = (
        _get_cached_jpg(nrm_file, max_dim=normal_dim, quality=68, grade_key="nrm")
        if os.path.exists(nrm_file)
        else None
    )
    rgh_src = None
    if include_roughness and os.path.exists(rgh_file):
        r_key = f"r_{grade_key}_{rough_gain:.2f}_{rough_lift:.2f}"
        rgh_src = _get_cached_jpg(
            rgh_file,
            max_dim=rough_dim,
            quality=68,
            grade_key=r_key,
            lift=rough_lift,
            gain=rough_gain,
            clamp_range=rough_clamp,
        )

    return _build_textured_pbr_mat(
        name,
        alb_src,
        normal_path=nrm_src,
        rough_path=rgh_src,
        tint=mat_tint,
        base_rough=base_rough,
        normal_strength=normal_strength,
        metallic=metallic,
        specular_ior=specular_ior,
        uv_repeat=uv_repeat,
        coat_weight=coat_weight,
        coat_rough=coat_rough,
    )


def make_repo_pbr_material(
    name,
    rel_folder,
    albedo_file="albedo.jpg",
    normal_file="normal.jpg",
    roughness_file="roughness.jpg",
    tint=(1.0, 1.0, 1.0),
    rough_mult=1.0,
    normal_strength=0.80,
    max_dim=384,
    include_roughness_map=False,
    uv_repeat=(1.0, 1.0),
):
    """Maps legacy LOC-07 repo PBR requests onto real PolyHaven pbr_fp07 photogrammetry maps where available!"""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    # Route key architectural folders directly to real scanned PolyHaven photogrammetry!
    if rel_folder == "facades/brick_terracotta":
        return make_fp07_pbr_material(
            name, "brick_red", grade_key="harare_brick",
            gain=1.08, lift=0.02, tint=(1.04, 0.95, 0.90),
            normal_strength=normal_strength, rough_clamp=(0.55, 0.94), uv_repeat=uv_repeat,
        )
    if rel_folder == "facades/sandstone":
        return make_fp07_pbr_material(
            name, "stone_ashlar", grade_key="harare_sand",
            gain=1.02, tint=tint, normal_strength=normal_strength,
            rough_clamp=(0.55, 0.92), uv_repeat=uv_repeat,
        )
    if rel_folder == "asphalt_harare":
        return make_fp07_pbr_material(
            name, "asphalt_worn", grade_key="harare_asp",
            gain=1.10, lift=0.05, tint=(1.03, 0.99, 0.93),
            normal_strength=normal_strength, rough_clamp=(0.62, 0.95), uv_repeat=uv_repeat,
        )
    if rel_folder == "harare_sidewalk_slabs":
        return make_fp07_pbr_material(
            name, "pavers_interlock", grade_key="harare_pave",
            gain=1.22, lift=0.07, tint=(1.02, 0.99, 0.94),
            normal_strength=max(0.65, normal_strength), rough_clamp=(0.58, 0.92), uv_repeat=uv_repeat,
        )
    if rel_folder == "kerb_stone":
        return make_fp07_pbr_material(
            name, "concrete_raw", grade_key="harare_kerb",
            gain=1.32, lift=0.12, tint=(1.02, 0.99, 0.93),
            normal_strength=normal_strength, rough_clamp=(0.62, 0.94), uv_repeat=uv_repeat,
        )
    if rel_folder == "grass_highveld":
        return make_fp07_pbr_material(
            name, "grass_lawn", grade_key="harare_grass",
            gain=1.05, tint=(0.98, 1.02, 0.88),
            normal_strength=0.75, rough_clamp=(0.68, 0.96), uv_repeat=uv_repeat,
        )
    if rel_folder == "facades/modern_concrete":
        return make_fp07_pbr_material(
            name, "plaster_stucco", grade_key="harare_plaster_bright",
            target_mean=(0.91, 0.88, 0.82), detail_strength=0.38,
            normal_strength=min(0.32, normal_strength), rough_clamp=(0.65, 0.94), uv_repeat=uv_repeat,
        )

    folder = os.path.join(PBR_ROOT, rel_folder)
    eff_dim = min(max_dim, 256)
    alb_src = _get_cached_jpg(os.path.join(folder, albedo_file), max_dim=320, quality=72)
    nrm_src = _get_cached_jpg(os.path.join(folder, normal_file), max_dim=eff_dim, quality=68)
    rgh_src = (
        _get_cached_jpg(os.path.join(folder, roughness_file), max_dim=128, quality=68)
        if include_roughness_map
        else None
    )
    return _build_textured_pbr_mat(
        name,
        alb_src,
        normal_path=nrm_src,
        rough_path=rgh_src,
        tint=tint,
        base_rough=min(0.96, max(0.14, 0.72 * rough_mult)),
        normal_strength=normal_strength,
        uv_repeat=uv_repeat,
    )


def make_pbr_solid(name, color, roughness=0.55, metallic=0.0, emission=None, emission_strength=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_shopfront_glass(name="shopfront_glass", tint=(0.86, 0.94, 0.97), alpha=0.10):
    """Architectural shopfront glass with realistic crisp reflections & crystal-clear interior visibility."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (tint[0], tint[1], tint[2], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.025
    bsdf.inputs["Metallic"].default_value = 0.02
    bsdf.inputs["IOR"].default_value = 1.45
    bsdf.inputs["Alpha"].default_value = alpha
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.80
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    return mat


def make_water_material(name="fountain_water"):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.08, 0.42, 0.52, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.03
    bsdf.inputs["Metallic"].default_value = 0.04
    bsdf.inputs["IOR"].default_value = 1.333
    bsdf.inputs["Alpha"].default_value = 0.72
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    return mat


# ---------------------------------------------------------------------------
# Photogrammetry-Backed Architectural PBR Helpers
# ---------------------------------------------------------------------------

def make_terracotta_tile_pbr(name="harare_terracotta_tiles", seed=17, brown_variant=False):
    """Real scanned PolyHaven clay roof tiles (NO flat salmon plastic!)."""
    folder = "roof_brown_tile" if brown_variant else "roof_terracotta"
    gkey = "roof_brn" if brown_variant else "roof_terra"
    return make_fp07_pbr_material(
        name,
        folder,
        albedo_dim=384,
        normal_dim=256,
        rough_dim=128,
        grade_key=gkey,
        gain=1.04,
        tint=(1.04, 0.96, 0.90) if not brown_variant else (1.02, 0.98, 0.94),
        normal_strength=1.15,
        rough_clamp=(0.48, 0.94),
    )


def make_jacaranda_bark_pbr(name="jacaranda_bark_pbr", seed=23):
    """Real scanned PolyHaven deeply furrowed rough tree bark PBR."""
    return make_fp07_pbr_material(
        name,
        "bark_furrowed",
        albedo_dim=384,
        normal_dim=256,
        rough_dim=128,
        grade_key="jac_bark",
        gain=0.92,
        tint=(0.94, 0.90, 0.86),
        normal_strength=1.20,
        rough_clamp=(0.74, 0.98),
    )


def make_rhodesian_teak_parquet_pbr(name="rhodesian_teak_parquet", seed=31):
    """Real scanned PolyHaven herringbone parquet graded to warm varnished Rhodesian Teak!"""
    return make_fp07_pbr_material(
        name,
        "wood_parquet",
        albedo_dim=384,
        normal_dim=256,
        rough_dim=128,
        grade_key="rhod_teak",
        gain=0.92,
        tint=(1.02, 0.78, 0.58),
        detail_strength=1.18,
        rough_gain=0.45,
        rough_lift=0.06,
        rough_clamp=(0.14, 0.42),
        normal_strength=0.52,
        specular_ior=0.60,
        coat_weight=0.22,
        coat_rough=0.18,
    )


def make_raw_concrete_column_pbr(name="avondale_raw_concrete_col", seed=89):
    """Real scanned PolyHaven weathered raw concrete graded to sunlit Harare colonnade concrete."""
    return make_fp07_pbr_material(
        name,
        "concrete_raw",
        albedo_dim=384,
        normal_dim=256,
        rough_dim=128,
        grade_key="col_conc",
        gain=1.34,
        lift=0.14,
        tint=(1.03, 0.99, 0.92),
        detail_strength=0.92,
        normal_strength=0.82,
        rough_clamp=(0.64, 0.95),
    )


def make_corrugated_iron_pbr(name="harare_corrugated_ibr", base_rgb=(0.56, 0.59, 0.62), seed=83):
    """Real scanned PolyHaven corrugated galvanized iron PBR."""
    return make_fp07_pbr_material(
        name,
        "corrugated_metal",
        albedo_dim=384,
        normal_dim=256,
        rough_dim=128,
        grade_key=f"ibr_{int(base_rgb[0]*100)}",
        gain=1.08,
        tint=(base_rgb[0] * 1.4, base_rgb[1] * 1.4, base_rgb[2] * 1.4),
        metallic=0.72,
        normal_strength=1.05,
        rough_clamp=(0.24, 0.72),
    )


def make_mukwa_wood_pbr(name="mukwa_wood_pbr", base_rgb=(0.24, 0.12, 0.055), roughness=0.36, seed=67):
    """Real scanned PolyHaven timber planks graded to rich oiled Mukwa / weathered teak."""
    lum = sum(base_rgb) / 3.0
    if lum < 0.18:
        gkey = "mukwa_dark"
        tint = (0.72, 0.44, 0.24)
        gain = 0.85
    elif lum < 0.28:
        gkey = "mukwa_med"
        tint = (0.94, 0.66, 0.42)
        gain = 1.02
    else:
        gkey = "mukwa_oak"
        tint = (1.16, 0.88, 0.58)
        gain = 1.18
    return make_fp07_pbr_material(
        name,
        "wood_weathered",
        albedo_dim=384,
        normal_dim=256,
        rough_dim=128,
        grade_key=gkey,
        gain=gain,
        tint=tint,
        rough_gain=0.62 if roughness < 0.40 else 0.88,
        rough_clamp=(max(0.18, roughness - 0.14), min(0.85, roughness + 0.22)),
        normal_strength=0.48 if roughness < 0.40 else 0.78,
        specular_ior=0.55,
    )


def make_fabric_pbr(name, base_rgb, roughness=0.88, seed=61):
    """Real scanned PolyHaven fabric weave normal & roughness maps tinted to upholstery color."""
    return make_fp07_pbr_material(
        name,
        "fabric_upholstery",
        normal_dim=256,
        rough_dim=128,
        solid_albedo_rgb=base_rgb,
        grade_key=f"fab_{seed}",
        rough_gain=0.95,
        rough_lift=0.05,
        rough_clamp=(0.72, 0.96),
        base_rough=roughness,
        normal_strength=0.55,
        uv_repeat=(2.2, 2.2),
    )


def make_weathered_kerb_paint_pbr(name, is_white=True):
    """Weathered, scuffed Harare black-and-white painted concrete kerbstones (never flat plastic!)."""
    if is_white:
        return make_fp07_pbr_material(
            name,
            "concrete_raw",
            albedo_dim=256,
            normal_dim=256,
            rough_dim=128,
            grade_key="kerb_wht",
            target_mean=(0.82, 0.80, 0.74),
            detail_strength=0.55,
            normal_strength=0.75,
            rough_clamp=(0.68, 0.95),
        )
    return make_fp07_pbr_material(
        name,
        "concrete_raw",
        albedo_dim=256,
        normal_dim=256,
        rough_dim=128,
        grade_key="kerb_blk",
        target_mean=(0.10, 0.10, 0.11),
        detail_strength=0.35,
        normal_strength=0.75,
        rough_clamp=(0.72, 0.96),
    )


def make_louvered_aluminum_pbr(name="avondale_louver_aluminum", seed=93):
    """256px satin silver-white brushed anodized aluminum for Avondale horizontal fascia louvers."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = f"alu_louver_v3_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_256_q76.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_256_q72.jpg")
    if not (os.path.exists(alb_p) and os.path.exists(nrm_p)):
        sz = 256
        brush = tileable_noise(sz, [(12, 0.4), (36, 0.35), (84, 0.25)], seed=seed, aniso_x=0.30, aniso_y=3.5)
        dust = tileable_noise(sz, [(6, 0.6), (18, 0.4)], seed=seed + 4)
        base = 0.78 + 0.08 * (brush - 0.5) - 0.05 * dust
        alb = np.stack((base * 0.97, base * 0.99, base * 1.02), axis=-1)
        nrm = height_to_normal(np.clip(0.45 + 0.35 * brush, 0.0, 1.0), strength=1.2)
        alb_p = save_np_jpg(alb, f"{key}_alb", quality=76)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=72)
    return _build_textured_pbr_mat(
        name, alb_p, normal_path=nrm_p, base_rough=0.28, metallic=0.65, normal_strength=0.22, specular_ior=0.6
    )


# ---------------------------------------------------------------------------
# Specialized Interior & Graphic PBR Generators (Tiles, Rug, Granite, LCDs, Clocks)
# ---------------------------------------------------------------------------

def make_ceramic_kitchen_tile_pbr(
    name="glazed_cream_kitchen_tiles",
    tiles_per_side=4,
    base_rgb=(0.86, 0.81, 0.73),
    grout_rgb=(0.56, 0.53, 0.49),
    base_rough=0.20,
    seed=41,
):
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"ceramic_{name}_{tiles_per_side}_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_256_q76.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_256_q74.jpg")
    rgh_p = os.path.join(TEX_CACHE_DIR, f"{key}_rgh_128_q72.jpg")

    if not (os.path.exists(alb_p) and os.path.exists(nrm_p) and os.path.exists(rgh_p)):
        sz = 512
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        u = (xx / float(sz)) * tiles_per_side
        v = (yy / float(sz)) * tiles_per_side
        iu = np.floor(u).astype(np.int32)
        iv = np.floor(v).astype(np.int32)
        fu = u - iu
        fv = v - iv

        ed = np.minimum(np.minimum(fu, 1.0 - fu), np.minimum(fv, 1.0 - fv))
        tile_mask = np.clip((ed - 0.018) / 0.022, 0.0, 1.0)
        marble = tileable_noise(sz, [(6, 0.55), (18, 0.30), (48, 0.15)], seed=seed)
        rng = np.random.default_rng(seed)
        tvar = rng.uniform(-0.03, 0.03, size=(tiles_per_side, tiles_per_side)).astype(np.float32)
        tv = tvar[iv % tiles_per_side, iu % tiles_per_side]

        r = base_rgb[0] + tv + 0.05 * (marble - 0.5)
        g = base_rgb[1] + tv + 0.045 * (marble - 0.5)
        b = base_rgb[2] + tv + 0.04 * (marble - 0.5)

        alb = np.stack(
            (
                r * tile_mask + grout_rgb[0] * (1.0 - tile_mask),
                g * tile_mask + grout_rgb[1] * (1.0 - tile_mask),
                b * tile_mask + grout_rgb[2] * (1.0 - tile_mask),
            ),
            axis=-1,
        )
        height = np.clip(0.25 + 0.72 * tile_mask + 0.03 * marble, 0.0, 1.0)
        nrm = height_to_normal(height, strength=3.0)
        rgh_val = np.clip(base_rough * tile_mask + 0.78 * (1.0 - tile_mask) + 0.04 * (marble - 0.5), 0.14, 0.85)
        rgh_128 = rgh_val[::4, ::4]
        rgh_rgb = np.stack((rgh_128, rgh_128, rgh_128), axis=-1)

        alb_p = save_np_jpg(alb, f"{key}_alb", quality=76)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=74)
        rgh_p = save_np_jpg(rgh_rgb, f"{key}_rgh", quality=72)

    return _build_textured_pbr_mat(
        name, alb_p, normal_path=nrm_p, rough_path=rgh_p,
        base_rough=base_rough, normal_strength=0.42, specular_ior=0.58,
    )


def make_backsplash_tile_pbr(name="kitchen_backsplash_tiles", seed=47):
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"backsplash_v3_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_256_q76.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_256_q74.jpg")

    if not (os.path.exists(alb_p) and os.path.exists(nrm_p)):
        sz = 256
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        rows, cols = 8, 4
        v = (yy / float(sz)) * rows
        iv = np.floor(v).astype(np.int32)
        u = (xx / float(sz)) * cols + 0.5 * (iv % 2)
        iu = np.floor(u).astype(np.int32)
        fu = u - iu
        fv = v - iv
        ed = np.minimum(np.minimum(fu, 1.0 - fu) * 2.0, np.minimum(fv, 1.0 - fv))
        tmask = np.clip((ed - 0.045) / 0.04, 0.0, 1.0)
        rng = np.random.default_rng(seed)
        tv = rng.uniform(-0.035, 0.035, size=(rows, cols + 2)).astype(np.float32)[iv % rows, iu % (cols + 2)]
        noise = tileable_noise(sz, [(8, 0.6), (24, 0.4)], seed=seed)
        r = (0.90 + tv + 0.025 * (noise - 0.5)) * tmask + 0.66 * (1.0 - tmask)
        g = (0.89 + tv + 0.025 * (noise - 0.5)) * tmask + 0.64 * (1.0 - tmask)
        b = (0.84 + tv + 0.025 * (noise - 0.5)) * tmask + 0.60 * (1.0 - tmask)
        alb = np.stack((r, g, b), axis=-1)
        height = np.clip(0.2 + 0.78 * tmask + 0.02 * noise, 0.0, 1.0)
        nrm = height_to_normal(height, strength=2.8)
        alb_p = save_np_jpg(alb, f"{key}_alb", quality=76)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=74)

    return _build_textured_pbr_mat(
        name, alb_p, normal_path=nrm_p, base_rough=0.14, normal_strength=0.45, specular_ior=0.64
    )


def make_zimbabwean_rug_pbr(name="moyo_zimbabwean_rug", seed=53):
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"zimrug_v3_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_256_q78.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_256_q72.jpg")

    if not (os.path.exists(alb_p) and os.path.exists(nrm_p)):
        sz = 512
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        u = xx / float(sz)
        v = yy / float(sz)
        warp = 0.5 + 0.5 * np.sin(xx * math.pi * 0.85)
        weft = 0.5 + 0.5 * np.sin(yy * math.pi * 0.85)
        weave = 0.55 * warp + 0.45 * weft
        fuzz = tileable_noise(sz, [(24, 0.5), (64, 0.5)], seed=seed)
        du = np.minimum(u, 1.0 - u)
        dv = np.minimum(v, 1.0 - v)
        bdist = np.minimum(du, dv)

        c_field = np.array([0.46, 0.14, 0.09], dtype=np.float32)
        c_ochre = np.array([0.78, 0.54, 0.18], dtype=np.float32)
        c_dark = np.array([0.14, 0.10, 0.08], dtype=np.float32)
        c_cream = np.array([0.86, 0.79, 0.67], dtype=np.float32)

        img = np.broadcast_to(c_field, (sz, sz, 3)).copy()
        cx = np.abs((u - 0.5) * 6.0)
        cy = np.abs((v - 0.5) * 4.5)
        diam = np.abs(((cx % 1.0) - 0.5)) + np.abs(((cy % 1.0) - 0.5))
        in_center = bdist > 0.15
        img[in_center & (diam > 0.36) & (diam < 0.46)] = c_ochre
        img[in_center & (diam < 0.16)] = c_cream

        m_b1 = (bdist >= 0.025) & (bdist < 0.065)
        m_b2 = (bdist >= 0.065) & (bdist < 0.125)
        m_b3 = (bdist >= 0.125) & (bdist < 0.150)
        img[bdist < 0.025] = c_dark
        img[m_b1] = c_ochre
        img[m_b2] = c_dark
        img[m_b3] = c_cream
        zig = np.abs(((u * 18.0 + v * 18.0) % 1.0) - 0.5)
        img[m_b2 & (zig < 0.18)] = c_ochre

        shade = 0.80 + 0.24 * weave + 0.12 * (fuzz - 0.5)
        alb = np.clip(img * shade[:, :, None], 0.0, 1.0)
        height = np.clip(0.5 + 0.35 * weave + 0.15 * fuzz, 0.0, 1.0)
        nrm = height_to_normal(height, strength=2.6)
        alb_p = save_np_jpg(alb, f"{key}_alb", quality=78)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=72)

    return _build_textured_pbr_mat(name, alb_p, normal_path=nrm_p, base_rough=0.92, normal_strength=0.72)


def make_granite_pbr(name="zimbabwe_nero_granite", seed=71):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = f"granite_v3_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_256_q76.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_256_q72.jpg")
    if not (os.path.exists(alb_p) and os.path.exists(nrm_p)):
        sz = 256
        n1 = tileable_noise(sz, [(12, 0.4), (36, 0.35), (84, 0.25)], seed=seed)
        fleck = tileable_noise(sz, [(64, 0.5), (120, 0.5)], seed=seed + 5)
        quartz = np.clip((fleck - 0.68) * 3.6, 0.0, 1.0)
        base = 0.06 + 0.08 * n1
        alb = np.stack((base + 0.24 * quartz, base + 0.23 * quartz, base + 0.22 * quartz), axis=-1)
        nrm = height_to_normal(np.clip(0.5 + 0.2 * n1 + 0.1 * quartz, 0.0, 1.0), strength=0.8)
        alb_p = save_np_jpg(alb, f"{key}_alb", quality=76)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=72)
    return _build_textured_pbr_mat(
        name, alb_p, normal_path=nrm_p, base_rough=0.14, normal_strength=0.16, specular_ior=0.68
    )


def make_shadecloth_pbr(name, base_rgb, seed=79):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = f"shade_{name}_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_256_q74.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_256_q72.jpg")
    if not (os.path.exists(alb_p) and os.path.exists(nrm_p)):
        sz = 256
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        mesh_g = (0.5 + 0.5 * np.sin(xx * math.pi * 0.6)) * (0.5 + 0.5 * np.sin(yy * math.pi * 0.6))
        n = tileable_noise(sz, [(8, 0.6), (24, 0.4)], seed=seed)
        mod = 0.72 + 0.34 * mesh_g + 0.12 * (n - 0.5)
        alb = np.stack((base_rgb[0] * mod, base_rgb[1] * mod, base_rgb[2] * mod), axis=-1)
        nrm = height_to_normal(np.clip(0.3 + 0.55 * mesh_g + 0.15 * n, 0.0, 1.0), strength=2.6)
        alb_p = save_np_jpg(alb, f"{key}_alb", quality=74)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=72)
    return _build_textured_pbr_mat(name, alb_p, normal_path=nrm_p, base_rough=0.82, normal_strength=0.55)


def make_sheer_curtain_material(name="moyo_sheer_curtain", tint=(0.98, 0.96, 0.92), alpha=0.44):
    """Soft airy backlit translucent sheer linen curtain material for sunlit casement windows."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (tint[0], tint[1], tint[2], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.84
    bsdf.inputs["Alpha"].default_value = alpha
    if "Transmission Weight" in bsdf.inputs:
        bsdf.inputs["Transmission Weight"].default_value = 0.30
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = 0.40
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = 0.35
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    mat.use_backface_culling = False
    return mat


def make_zimbabwe_flag_material(name="avondale_zim_flag", variant="zimbabwe"):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = f"flag_{name}_{variant}_v3"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_160_q78.jpg")
    if not os.path.exists(alb_p):
        h, w = 160, 256
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        u = xx / float(w)
        v = yy / float(h)
        arr = np.zeros((h, w, 3), dtype=np.float32)
        if variant == "zimbabwe":
            stripes = [
                (0.03, 0.40, 0.15), (0.90, 0.70, 0.08), (0.74, 0.10, 0.12),
                (0.05, 0.05, 0.06), (0.74, 0.10, 0.12), (0.90, 0.70, 0.08), (0.03, 0.40, 0.15),
            ]
            idx = np.clip((v * 7.0).astype(np.int32), 0, 6)
            for s_i, col_c in enumerate(stripes):
                arr[idx == s_i] = col_c
            tri_lim = 0.34 * (1.0 - np.abs(v - 0.5) * 2.0)
            arr[u < tri_lim + 0.018] = (0.04, 0.04, 0.05)
            arr[u < tri_lim] = (0.95, 0.95, 0.93)
            d_star = np.hypot((u - 0.115) * 1.6, v - 0.50)
            arr[d_star < 0.085] = (0.78, 0.12, 0.12)
            arr[d_star < 0.045] = (0.92, 0.72, 0.12)
        elif variant == "harare_blue":
            arr[:, :] = (0.06, 0.20, 0.46)
            arr[(v > 0.38) & (v < 0.62), :] = (0.92, 0.74, 0.16)
            arr[(u > 0.14) & (u < 0.34) & (v > 0.28) & (v < 0.72), :] = (0.82, 0.14, 0.14)
        else:
            arr[:, :] = (0.05, 0.32, 0.18)
            arr[(v > 0.42) & (v < 0.58), :] = (0.95, 0.94, 0.88)
            arr[np.hypot((u - 0.32) * 1.4, v - 0.5) < 0.18] = (0.90, 0.68, 0.14)
        fold = 0.88 + 0.12 * np.sin(u * 14.0 + v * 3.0)
        arr = np.clip(arr * fold[:, :, None], 0.0, 1.0)
        alb_p = save_np_jpg(arr, key, quality=78)
    mat = _build_textured_pbr_mat(name, alb_p, base_rough=0.78)
    mat.use_backface_culling = False
    return mat


def make_sunsynk_inverter_lcd_pbr(name="moyo_sunsynk_lcd"):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = "sunsynk_lcd_v4"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_240_q78.jpg")
    if not os.path.exists(alb_p):
        h, w = 240, 384
        arr = np.zeros((h, w, 3), dtype=np.float32)
        arr[:, :, 0] = 0.025
        arr[:, :, 1] = 0.085
        arr[:, :, 2] = 0.145
        arr[:5, :, :] = (0.14, 0.68, 0.88)
        arr[-5:, :, :] = (0.14, 0.68, 0.88)
        arr[:, :5, :] = (0.14, 0.68, 0.88)
        arr[:, -5:, :] = (0.14, 0.68, 0.88)
        arr[5:44, 5:w - 5, :] = (0.04, 0.18, 0.30)
        arr[44:47, 5:w - 5, :] = (0.18, 0.76, 0.94)
        _draw_text_rgb(arr, "SUNSYNK 5KVA HYBRID", 14, (0.94, 0.98, 1.0), scale=3)
        _draw_text_rgb(arr, "PV 3.4KW  BAT 98%", 64, (0.28, 0.98, 0.56), scale=3)
        _draw_text_rgb(arr, "LOAD 1.2KW  230V", 104, (0.98, 0.84, 0.28), scale=3)
        _draw_text_rgb(arr, "ZESA: BACKUP OK", 144, (0.42, 0.90, 1.0), scale=3)
        bar_y0, bar_y1 = 186, 220
        arr[bar_y0 - 3:bar_y1 + 3, 28:356, :] = (0.22, 0.72, 0.86)
        arr[bar_y0:bar_y1, 31:353, :] = (0.02, 0.06, 0.10)
        for seg in range(10):
            sx0 = 36 + seg * 31
            sx1 = sx0 + 25
            col_s = (0.18, 0.95, 0.44) if seg < 9 else (0.12, 0.24, 0.20)
            arr[bar_y0 + 4:bar_y1 - 4, sx0:sx1, :] = col_s
        alb_p = save_np_jpg(arr, key, quality=78)
    return _build_textured_pbr_mat(name, alb_p, base_rough=0.14, emit_from_albedo=1.45)


def make_zesa_prepaid_meter_lcd_pbr(name="moyo_zesa_meter_lcd"):
    """Authentic grey Zimbabwean ZESA prepaid electricity meter face with backlit LCD & keypad."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = "zesa_prepaid_v3"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_256_q78.jpg")
    if not os.path.exists(alb_p):
        h, w = 256, 192
        arr = np.ones((h, w, 3), dtype=np.float32) * 0.76
        # Header stripe
        arr[8:38, 10:182, :] = (0.12, 0.26, 0.44)
        _draw_text_rgb(arr, "ZESA PREPAID", 16, (0.96, 0.96, 0.94), scale=2)
        # Greenish monochrome backlit LCD panel
        arr[48:102, 18:174, :] = (0.14, 0.18, 0.16)
        arr[53:97, 23:169, :] = (0.58, 0.74, 0.56)
        _draw_text_rgb(arr, "142.8 KWH", 64, (0.06, 0.10, 0.08), scale=2)
        # Status LEDs
        arr[110:120, 32:44, :] = (0.12, 0.86, 0.30)
        arr[110:120, 56:68, :] = (0.88, 0.20, 0.14)
        # 3x4 numeric keypad buttons
        for r in range(4):
            for c in range(3):
                by0 = 132 + r * 28
                bx0 = 32 + c * 46
                btn_col = (0.20, 0.22, 0.25)
                if r == 3 and c == 0:
                    btn_col = (0.72, 0.16, 0.14)
                elif r == 3 and c == 2:
                    btn_col = (0.12, 0.34, 0.64)
                arr[by0:by0 + 20, bx0:bx0 + 34, :] = btn_col
        alb_p = save_np_jpg(arr, key, quality=78)
    return _build_textured_pbr_mat(name, alb_p, base_rough=0.34, emit_from_albedo=0.14)


def make_type_g_socket_pbr(name="moyo_zim_socket_typeg"):
    """Authentic Zimbabwean BS 1363 3-pin Type-G twin switched wall socket faceplate."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = "typeg_socket_v3"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_128_q78.jpg")
    if not os.path.exists(alb_p):
        h, w = 128, 224
        arr = np.ones((h, w, 3), dtype=np.float32) * 0.93
        # Outer bevel shadow
        arr[:4, :, :] = 0.76
        arr[-4:, :, :] = 0.70
        arr[:, :4, :] = 0.76
        arr[:, -4:, :] = 0.70
        # Two 3-pin Type-G outlets (top vertical Earth pin, bottom horizontal L & N pins + rocker switch)
        for cx in (64, 160):
            # Earth slot (vertical rectangle)
            arr[28:52, cx - 4:cx + 4, :] = 0.08
            # Neutral & Live slots (horizontal rectangles)
            arr[68:76, cx - 28:cx - 10, :] = 0.08
            arr[68:76, cx + 10:cx + 28, :] = 0.08
            # Red-tipped rocker switch next to socket
            sx = cx - 42 if cx < 112 else cx + 30
            arr[30:62, sx:sx + 14, :] = 0.84
            arr[30:38, sx + 2:sx + 12, :] = (0.82, 0.14, 0.12)
        alb_p = save_np_jpg(arr, key, quality=78)
    return _build_textured_pbr_mat(name, alb_p, base_rough=0.28)


def make_newspaper_material(name="moyo_harare_newspaper"):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = "harare_newspaper_v3"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_192_q78.jpg")
    if not os.path.exists(alb_p):
        h, w = 192, 256
        arr = np.ones((h, w, 3), dtype=np.float32)
        arr[:, :, 0], arr[:, :, 1], arr[:, :, 2] = 0.88, 0.85, 0.78
        arr[12:42, 14:242, :] = (0.14, 0.16, 0.20)
        _draw_text_rgb(arr, "THE HARARE HERALD", 20, (0.96, 0.95, 0.92), scale=2)
        arr[46:49, 14:242, :] = (0.58, 0.12, 0.10)
        arr[58:124, 16:124, :] = (0.34, 0.36, 0.38)
        arr[62:120, 20:120, :] = (0.56, 0.48, 0.42)
        for ry in range(60, 176, 8):
            arr[ry:ry + 3, 134:240, :] = (0.24, 0.23, 0.22)
        for ry in range(132, 176, 8):
            arr[ry:ry + 3, 16:124, :] = (0.24, 0.23, 0.22)
        alb_p = save_np_jpg(arr, key, quality=78)
    return _build_textured_pbr_mat(name, alb_p, base_rough=0.84)


# ---------------------------------------------------------------------------
# Crisp Clock Face Dial with Roman Numerals
# ---------------------------------------------------------------------------

def _draw_segment_aa(img, x0, y0, x1, y1, thickness, color):
    h, w, _ = img.shape
    xmin = max(0, int(min(x0, x1) - thickness - 2))
    xmax = min(w - 1, int(max(x0, x1) + thickness + 2))
    ymin = max(0, int(min(y0, y1) - thickness - 2))
    ymax = min(h - 1, int(max(y0, y1) + thickness + 2))
    if xmax <= xmin or ymax <= ymin:
        return
    yy, xx = np.mgrid[ymin:ymax + 1, xmin:xmax + 1].astype(np.float32)
    vx, vy = x1 - x0, y1 - y0
    l2 = vx * vx + vy * vy + 1e-8
    t = np.clip(((xx - x0) * vx + (yy - y0) * vy) / l2, 0.0, 1.0)
    px = x0 + t * vx
    py = y0 + t * vy
    dist = np.hypot(xx - px, yy - py)
    alpha = np.clip(1.0 - (dist - thickness * 0.5) / 1.25, 0.0, 1.0)
    sub = img[ymin:ymax + 1, xmin:xmax + 1]
    img[ymin:ymax + 1, xmin:xmax + 1] = sub * (1.0 - alpha[:, :, None]) + np.array(color, dtype=np.float32) * alpha[:, :, None]


def _draw_roman_glyph(img, cx, cy, label, height_px, color):
    char_w = height_px * 0.56
    gap = height_px * 0.16
    total_w = len(label) * char_w + max(0, len(label) - 1) * gap
    x_cur = cx - total_w * 0.5
    th = max(2.2, height_px * 0.14)
    y_top = cy - height_px * 0.5
    y_bot = cy + height_px * 0.5
    for ch in label:
        xm = x_cur + char_w * 0.5
        if ch == "I":
            _draw_segment_aa(img, xm, y_top, xm, y_bot, th, color)
            _draw_segment_aa(img, xm - char_w * 0.32, y_top, xm + char_w * 0.32, y_top, th * 0.72, color)
            _draw_segment_aa(img, xm - char_w * 0.32, y_bot, xm + char_w * 0.32, y_bot, th * 0.72, color)
        elif ch == "V":
            _draw_segment_aa(img, x_cur + char_w * 0.08, y_top, xm, y_bot, th, color)
            _draw_segment_aa(img, x_cur + char_w * 0.92, y_top, xm, y_bot, th, color)
            _draw_segment_aa(img, x_cur, y_top, x_cur + char_w * 0.28, y_top, th * 0.65, color)
            _draw_segment_aa(img, x_cur + char_w * 0.72, y_top, x_cur + char_w, y_top, th * 0.65, color)
        elif ch == "X":
            _draw_segment_aa(img, x_cur + char_w * 0.08, y_top, x_cur + char_w * 0.92, y_bot, th, color)
            _draw_segment_aa(img, x_cur + char_w * 0.92, y_top, x_cur + char_w * 0.08, y_bot, th, color)
            _draw_segment_aa(img, x_cur, y_top, x_cur + char_w * 0.26, y_top, th * 0.65, color)
            _draw_segment_aa(img, x_cur + char_w * 0.74, y_top, x_cur + char_w, y_top, th * 0.65, color)
            _draw_segment_aa(img, x_cur, y_bot, x_cur + char_w * 0.26, y_bot, th * 0.65, color)
            _draw_segment_aa(img, x_cur + char_w * 0.74, y_bot, x_cur + char_w, y_bot, th * 0.65, color)
        x_cur += char_w + gap


def make_clock_face_pbr(name="avondale_roman_clock_face"):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = "avondale_clock_dial_v3"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_256_q78.jpg")
    if not os.path.exists(alb_p):
        sz = 512
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        cx, cy = sz * 0.5, sz * 0.5
        r_norm = np.hypot(xx - cx, yy - cy) / (sz * 0.48)
        img = np.zeros((sz, sz, 3), dtype=np.float32)
        vig = np.clip(1.0 - 0.14 * np.power(r_norm, 2.2), 0.78, 1.0)
        img[:, :, 0], img[:, :, 1], img[:, :, 2] = 0.95 * vig, 0.92 * vig, 0.84 * vig
        ink = (0.06, 0.06, 0.07)
        brass_ink = (0.58, 0.44, 0.18)
        for rad, th, col in ((0.955, 0.014, ink), (0.875, 0.010, ink), (0.56, 0.010, brass_ink), (0.53, 0.006, ink)):
            ring_m = np.clip(1.0 - np.abs(r_norm - rad) / th, 0.0, 1.0)
            img = img * (1.0 - ring_m[:, :, None]) + np.array(col, dtype=np.float32) * ring_m[:, :, None]
        for m in range(60):
            ang = (m / 60.0) * math.tau - math.pi * 0.5
            r_in = 0.878 if m % 5 != 0 else 0.848
            w_t = 2.0 if m % 5 != 0 else 4.2
            x0, y0 = cx + math.cos(ang) * r_in * sz * 0.48, cy + math.sin(ang) * r_in * sz * 0.48
            x1, y1 = cx + math.cos(ang) * 0.952 * sz * 0.48, cy + math.sin(ang) * 0.952 * sz * 0.48
            _draw_segment_aa(img, x0, y0, x1, y1, w_t, ink)
        numerals = ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
        for i, num in enumerate(numerals):
            ang = (i / 12.0) * math.tau - math.pi * 0.5
            r_num = 0.72 * sz * 0.48
            h_px = 34.0 if len(num) <= 2 else (28.0 if len(num) == 3 else 24.0)
            _draw_roman_glyph(img, cx + math.cos(ang) * r_num, cy + math.sin(ang) * r_num, num, h_px, ink)
        alb_p = save_np_jpg(img, key, quality=78)
    return _build_textured_pbr_mat(name, alb_p, base_rough=0.22, emit_from_albedo=0.14)


def make_framed_art_material(name, style="jacaranda"):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = f"art_{name}_{style}_v3"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_224_q78.jpg")
    if not os.path.exists(alb_p):
        h, w = 224, 288
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        u, v = xx / float(w), yy / float(h)
        img = np.ones((h, w, 3), dtype=np.float32)
        img[:, :, 0], img[:, :, 1], img[:, :, 2] = 0.95, 0.93, 0.88
        in_art = (u > 0.11) & (u < 0.89) & (v > 0.13) & (v < 0.87)
        au = np.clip((u - 0.11) / 0.78, 0.0, 1.0)
        av = np.clip((v - 0.13) / 0.74, 0.0, 1.0)
        art = np.zeros((h, w, 3), dtype=np.float32)
        n_grain = tileable_noise(256, [(12, 0.5), (36, 0.5)], seed=19)[:h, :w]
        if style == "jacaranda":
            art[:, :, 0] = 0.92 - 0.40 * (1.0 - av)
            art[:, :, 1] = 0.58 - 0.18 * (1.0 - av)
            art[:, :, 2] = 0.42 + 0.36 * (1.0 - av)
            hill = 0.62 + 0.06 * np.sin(au * 6.0) + 0.04 * np.cos(au * 11.0)
            art[av > hill] = [0.22, 0.18, 0.24]
            art[av > 0.76] = [0.34, 0.25, 0.44]
            for cx_t, cy_t, rad in ((0.24, 0.46, 0.22), (0.76, 0.44, 0.24), (0.50, 0.38, 0.17)):
                d = np.hypot((au - cx_t) * 1.1, (av - cy_t) * 1.4)
                art[d < rad] = [0.42, 0.26, 0.66]
                art[d < rad * 0.65] = [0.60, 0.44, 0.82]
            for tx in (0.24, 0.76):
                art[(np.abs(au - tx) < 0.025) & (av > 0.50) & (av < 0.82)] = [0.12, 0.08, 0.06]
        elif style == "great_zimbabwe":
            art[:, :, 0] = 0.88 - 0.20 * av
            art[:, :, 1] = 0.72 - 0.24 * av
            art[:, :, 2] = 0.48 - 0.16 * av
            art[np.hypot(au - 0.72, av - 0.28) < 0.10] = [0.99, 0.92, 0.74]
            art[(av > 0.58) & (av < 0.84)] = [0.34, 0.29, 0.24]
            tower = (np.abs(au - 0.44) < (0.095 - 0.03 * (0.82 - av))) & (av > 0.30) & (av < 0.84)
            art[tower] = [0.26, 0.21, 0.17]
            art[av >= 0.84] = [0.20, 0.24, 0.14]
        else:
            art[:, :, 0] = 0.74 - 0.16 * av
            art[:, :, 1] = 0.64 - 0.16 * av
            art[:, :, 2] = 0.54 - 0.14 * av
            art[av > 0.68] = [0.38, 0.24, 0.18]
            for px, head_y, col_c in (
                (0.32, 0.38, [0.16, 0.34, 0.28]),
                (0.50, 0.34, [0.64, 0.24, 0.18]),
                (0.68, 0.44, [0.78, 0.58, 0.18]),
            ):
                head = np.hypot((au - px) * 1.2, (av - head_y) * 1.0) < 0.072
                body = (np.abs(au - px) < 0.088) & (av > head_y + 0.08) & (av < 0.84)
                art[body] = col_c
                art[head] = [0.20, 0.12, 0.08]
        art = np.clip(art * (0.90 + 0.18 * n_grain[:, :, None]), 0.0, 1.0)
        border = (
            ((np.abs(u - 0.11) < 0.008) | (np.abs(u - 0.89) < 0.008)) & (v > 0.125) & (v < 0.875)
        ) | (
            ((np.abs(v - 0.13) < 0.009) | (np.abs(v - 0.87) < 0.009)) & (u > 0.105) & (u < 0.895)
        )
        img[in_art] = art[in_art]
        img[border] = [0.22, 0.16, 0.12]
        alb_p = save_np_jpg(img, key, quality=78)
    return _build_textured_pbr_mat(name, alb_p, base_rough=0.12, specular_ior=0.65)


# ---------------------------------------------------------------------------
# Crisp Bitmap Signage & 3D Extruded Lettering
# ---------------------------------------------------------------------------

_FONT_5X7 = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    "D": ["11100", "10010", "10001", "10001", "10001", "10010", "11100"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "G": ["01110", "10001", "10000", "10111", "10001", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "J": ["00111", "00010", "00010", "00010", "10010", "10010", "01100"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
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
    "&": ["01100", "10010", "10100", "01000", "10101", "10010", "01101"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    ".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
    ":": ["00000", "01100", "01100", "00000", "01100", "01100", "00000"],
    "%": ["11001", "11010", "00100", "00100", "01011", "10011", "00000"],
    "/": ["00001", "00010", "00100", "00100", "01000", "10000", "00000"],
    "$": ["00100", "01111", "10100", "01110", "00101", "11110", "00100"],
    " ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
}


def _draw_text_rgb(arr, text, y_top, fg_rgb, scale=3):
    h, w, _ = arr.shape
    text = text.upper()
    char_w = 6 * scale
    total_w = max(1, len(text) * char_w - scale)
    x0 = max(4, (w - total_w) // 2)
    for ch in text:
        glyph = _FONT_5X7.get(ch, _FONT_5X7[" "])
        for row_i, row in enumerate(glyph):
            for col_i, bit in enumerate(row):
                if bit == "1":
                    py0 = y_top + row_i * scale
                    px0 = x0 + col_i * scale
                    py1 = min(h, py0 + scale)
                    px1 = min(w, px0 + scale)
                    if py0 >= 0 and px0 >= 0 and py0 < h and px0 < w:
                        arr[py0:py1, px0:px1, :] = fg_rgb
        x0 += char_w


def make_sign_material(
    name,
    lines,
    bg_rgb=(0.08, 0.24, 0.16),
    fg_rgb=(0.98, 0.94, 0.80),
    accent_rgb=(0.88, 0.68, 0.18),
    width=384,
    height=128,
    emit_from_albedo=0.35,
):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = f"sign_{name}_{width}x{height}_v3"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_{height}_q78.jpg")
    if not os.path.exists(alb_p):
        arr = np.zeros((height, width, 3), dtype=np.float32)
        arr[:, :, 0], arr[:, :, 1], arr[:, :, 2] = bg_rgb[0], bg_rgb[1], bg_rgb[2]
        border = max(3, height // 20)
        arr[:border, :, :] = accent_rgb
        arr[-border:, :, :] = accent_rgb
        arr[:, :border, :] = accent_rgb
        arr[:, -border:, :] = accent_rgb
        if len(lines) == 1:
            sc = max(2, min(6, (width - 24) // (max(1, len(lines[0])) * 6)))
            y_top = max(border + 4, (height - 7 * sc) // 2)
            _draw_text_rgb(arr, lines[0], y_top, fg_rgb, scale=sc)
        elif len(lines) == 2:
            sc1 = max(2, min(5, (width - 24) // (max(1, len(lines[0])) * 6)))
            sc2 = max(2, min(4, (width - 24) // (max(1, len(lines[1])) * 6)))
            y1 = max(border + 5, int(height * 0.18))
            y2 = min(height - border - 7 * sc2 - 4, int(height * 0.58))
            _draw_text_rgb(arr, lines[0], y1, fg_rgb, scale=sc1)
            _draw_text_rgb(arr, lines[1], y2, accent_rgb, scale=sc2)
        else:
            for idx, ln in enumerate(lines[:3]):
                sc = max(2, min(3, (width - 20) // (max(1, len(ln)) * 6)))
                yt = border + 6 + idx * int((height - 2 * border - 10) / 3)
                _draw_text_rgb(arr, ln, yt, fg_rgb if idx == 0 else accent_rgb, scale=sc)
        alb_p = save_np_jpg(arr, key, quality=78)
    return _build_textured_pbr_mat(name, alb_p, base_rough=0.28, emit_from_albedo=emit_from_albedo)


def add_sign_panel(col, name, center, width, height, mat, yaw_rad=0.0, thickness=0.06, frame_mat=None):
    if frame_mat is not None:
        bm_f = bmesh.new()
        add_box(bm_f, (0.0, 0.0, 0.0), (width + 0.06, thickness, height + 0.06))
        f_obj = finalize_bmesh(bm_f, f"{name}_frame", frame_mat, col, uv_scale=0.5)
        f_obj.location = Vector(center)
        f_obj.rotation_euler = Euler((0.0, 0.0, yaw_rad), "XYZ")

    bm = bmesh.new()
    hw, hh = width * 0.5, height * 0.5
    fy = -(thickness * 0.5 + 0.005)
    v0 = bm.verts.new((-hw, fy, -hh))
    v1 = bm.verts.new((hw, fy, -hh))
    v2 = bm.verts.new((hw, fy, hh))
    v3 = bm.verts.new((-hw, fy, hh))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.verify()
    for loop, uv in zip(face.loops, [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]):
        loop[uv_layer].uv = uv
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    obj.location = Vector(center)
    obj.rotation_euler = Euler((0.0, 0.0, yaw_rad), "XYZ")
    link_obj(obj, col)
    return obj


_CACHED_FONT = None


def _get_bold_font():
    global _CACHED_FONT
    if _CACHED_FONT is not None:
        try:
            _ = _CACHED_FONT.name
            return _CACHED_FONT
        except ReferenceError:
            _CACHED_FONT = None
    _CACHED_FONT = bpy.data.fonts.load(FONT_BOLD_PATH, check_existing=True)
    return _CACHED_FONT


def _create_3d_text_mesh(name, text, target_max_w, char_size, extrude_depth, mat):
    font = _get_bold_font()
    curve = bpy.data.curves.new(name=f"tmp_crv_{name}", type="FONT")
    curve.body = text
    curve.font = font
    curve.size = char_size
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.extrude = 0.0 if char_size < 0.48 else extrude_depth * 0.40
    curve.bevel_depth = 0.0
    curve.bevel_resolution = 0
    curve.resolution_u = 1

    tmp_obj = bpy.data.objects.new(f"tmp_txt_{name}", curve)
    bpy.context.scene.collection.objects.link(tmp_obj)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = tmp_obj.evaluated_get(depsgraph)
    raw_mesh = bpy.data.meshes.new_from_object(eval_obj)

    bpy.data.objects.remove(tmp_obj, do_unlink=True)
    bpy.data.curves.remove(curve, do_unlink=True)

    _bm = bmesh.new()
    _bm.from_mesh(raw_mesh)
    bmesh.ops.remove_doubles(_bm, verts=_bm.verts, dist=0.0015)
    bmesh.ops.dissolve_limit(_bm, angle_limit=math.radians(5.0), verts=_bm.verts, edges=_bm.edges)
    _bm.to_mesh(raw_mesh)
    _bm.free()

    xs = [v.co.x for v in raw_mesh.vertices]
    if xs:
        cur_w = max(xs) - min(xs)
        if cur_w > target_max_w and cur_w > 1e-4:
            sc = target_max_w / cur_w
            for v in raw_mesh.vertices:
                v.co.x *= sc
                v.co.y *= sc

    rot_m = Euler((math.pi * 0.5, 0.0, 0.0), "XYZ").to_matrix().to_4x4()
    raw_mesh.transform(rot_m)

    if not raw_mesh.uv_layers:
        raw_mesh.uv_layers.new(name="UVMap")
    raw_mesh.materials.append(mat)
    raw_mesh.name = name
    raw_mesh.update()
    return raw_mesh


def add_3d_text_sign(
    col,
    name,
    title,
    center,
    width,
    height,
    board_mat,
    letter_mat,
    frame_mat=None,
    subtitle=None,
    subtitle_mat=None,
    accent_bar_mat=None,
    yaw_rad=0.0,
    thickness=0.08,
    letter_extrude=0.032,
):
    bm_b = bmesh.new()
    add_box(bm_b, (0.0, 0.0, 0.0), (width, thickness, height))
    b_obj = finalize_bmesh(bm_b, f"{name}_board", board_mat, col, uv_scale=0.5, bevel_width=0.008)
    b_obj.location = Vector(center)
    b_obj.rotation_euler = Euler((0.0, 0.0, yaw_rad), "XYZ")

    if frame_mat is not None:
        bm_f = bmesh.new()
        ft = 0.045
        fd = thickness + 0.04
        add_box(bm_f, (0.0, -0.012, height * 0.5 + ft * 0.35), (width + ft * 1.6, fd, ft))
        add_box(bm_f, (0.0, -0.012, -(height * 0.5 + ft * 0.35)), (width + ft * 1.6, fd, ft))
        add_box(bm_f, (-(width * 0.5 + ft * 0.35), -0.012, 0.0), (ft, fd, height + ft * 0.8))
        add_box(bm_f, (width * 0.5 + ft * 0.35, -0.012, 0.0), (ft, fd, height + ft * 0.8))
        f_obj = finalize_bmesh(bm_f, f"{name}_frame", frame_mat, col, uv_scale=0.6)
        f_obj.location = Vector(center)
        f_obj.rotation_euler = Euler((0.0, 0.0, yaw_rad), "XYZ")

    if accent_bar_mat is not None:
        bm_a = bmesh.new()
        add_box(bm_a, (0.0, -(thickness * 0.5 + 0.008), -height * 0.37), (width * 0.94, 0.014, 0.032))
        a_obj = finalize_bmesh(bm_a, f"{name}_accent", accent_bar_mat, col)
        a_obj.location = Vector(center)
        a_obj.rotation_euler = Euler((0.0, 0.0, yaw_rad), "XYZ")

    rot_z = Euler((0.0, 0.0, yaw_rad), "XYZ").to_matrix()
    front_y = -(thickness * 0.5 + letter_extrude * 0.45)

    title_z = height * 0.14 if subtitle else 0.0
    title_size = height * (0.36 if subtitle else 0.44)
    m_title = _create_3d_text_mesh(f"{name}_letters", title, width * 0.88, title_size, letter_extrude, letter_mat)
    t_obj = bpy.data.objects.new(f"{name}_letters", m_title)
    t_obj.location = Vector(center) + (rot_z @ Vector((0.0, front_y, title_z)))
    t_obj.rotation_euler = Euler((0.0, 0.0, yaw_rad), "XYZ")
    link_obj(t_obj, col)

    if subtitle:
        smat = subtitle_mat if subtitle_mat is not None else letter_mat
        sub_z = -height * 0.21
        sub_size = height * 0.19
        m_sub = _create_3d_text_mesh(
            f"{name}_sub_letters", subtitle, width * 0.84, sub_size, letter_extrude * 0.65, smat
        )
        s_obj = bpy.data.objects.new(f"{name}_sub_letters", m_sub)
        s_obj.location = Vector(center) + (rot_z @ Vector((0.0, front_y + 0.004, sub_z)))
        s_obj.rotation_euler = Euler((0.0, 0.0, yaw_rad), "XYZ")
        link_obj(s_obj, col)

    return b_obj


# ---------------------------------------------------------------------------
# Fine-Scale Realistic Botanical Foliage Cards (ZERO Starfish!) + Jacaranda Trees
# ---------------------------------------------------------------------------

def make_leaf_card_material(name, base_rgb, tip_rgb, accent_rgb=None, seed=11, size=192, style="blossom"):
    """
    Fine-scale realistic botanical sprig & flower panicle alpha-cutout card with
    Subsurface Weight = 0.25 so Southern African sunlight filters naturally through leaves!
    NO chunky radial starfish shapes!
    """
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"leafcard_v3_{name}_{style}_{size}_{seed}"
    png_p = os.path.join(TEX_CACHE_DIR, f"{key}.png")
    if not os.path.exists(png_p):
        rng = np.random.default_rng(seed)
        arr = np.zeros((size, size, 4), dtype=np.float32)
        yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
        nx = (xx / float(size - 1)) * 2.0 - 1.0
        ny = (yy / float(size - 1)) * 2.0 - 1.0

        def _paint_ellipse(cx, cy, rx, ry, ang, col_rgb, shade_pow=1.0):
            dx, dy = nx - cx, ny - cy
            ca, sa = math.cos(ang), math.sin(ang)
            u = (dx * ca + dy * sa) / rx
            v = (-dx * sa + dy * ca) / ry
            d2 = u * u + v * v
            m = d2 <= 1.0
            if not np.any(m):
                return
            sh = 0.80 + 0.28 * (1.0 - np.clip(d2[m], 0.0, 1.0)) ** shade_pow
            arr[m, 0] = np.clip(col_rgb[0] * sh, 0.0, 1.0)
            arr[m, 1] = np.clip(col_rgb[1] * sh, 0.0, 1.0)
            arr[m, 2] = np.clip(col_rgb[2] * sh, 0.0, 1.0)
            arr[m, 3] = 1.0

        if style == "bipinnate":
            # Graceful arching botanical vine/fern twigs with 90+ tiny natural tapered leaflets
            stem_rgb = (base_rgb[0] * 0.55 + 0.08, base_rgb[1] * 0.52 + 0.05, base_rgb[2] * 0.45)
            for twig_i in range(4):
                t_ang = rng.uniform(-0.85, 0.85) + (twig_i - 1.5) * 0.42
                bend = rng.uniform(-0.45, 0.45)
                x0 = rng.uniform(-0.35, 0.35)
                y0 = rng.uniform(-0.85, -0.45)
                length = rng.uniform(1.15, 1.55)
                for step in range(1, 14):
                    s = step / 13.0
                    ang_s = t_ang + bend * s
                    px = x0 + math.sin(ang_s) * length * s
                    py = y0 + math.cos(ang_s) * length * s
                    if abs(px) > 0.88 or abs(py) > 0.88:
                        continue
                    # Fine woody rachis dot
                    _paint_ellipse(px, py, 0.018, 0.032, ang_s, stem_rgb)
                    # Paired delicate leaflets fanning naturally outward
                    leaf_scale = math.sin(s * math.pi * 0.88 + 0.15)
                    for side in (-1.0, 1.0):
                        la = ang_s + side * rng.uniform(0.75, 1.15)
                        off_d = 0.055 * (0.65 + 0.5 * leaf_scale)
                        lx = px + math.cos(la) * off_d
                        ly = py + math.sin(la) * off_d
                        t = float(np.clip(s * 0.65 + rng.uniform(-0.25, 0.35), 0.0, 1.0))
                        col_c = (
                            base_rgb[0] * (1.0 - t) + tip_rgb[0] * t,
                            base_rgb[1] * (1.0 - t) + tip_rgb[1] * t,
                            base_rgb[2] * (1.0 - t) + tip_rgb[2] * t,
                        )
                        rx = (0.048 + 0.038 * leaf_scale) * rng.uniform(0.8, 1.2)
                        ry = (0.022 + 0.018 * leaf_scale) * rng.uniform(0.8, 1.2)
                        _paint_ellipse(lx, ly, rx, ry, la, col_c, shade_pow=0.8)
            # Scatter 36 tiny overlapping filler leaves for rich organic cluster volume
            for _ in range(36):
                rc = math.sqrt(rng.uniform(0.02, 0.72))
                th = rng.uniform(0.0, math.tau)
                t = float(rng.uniform(0.0, 1.0))
                col_c = (
                    base_rgb[0] * (1.0 - t) + tip_rgb[0] * t,
                    base_rgb[1] * (1.0 - t) + tip_rgb[1] * t,
                    base_rgb[2] * (1.0 - t) + tip_rgb[2] * t,
                )
                _paint_ellipse(
                    math.cos(th) * rc * 0.82,
                    math.sin(th) * rc * 0.82,
                    rng.uniform(0.045, 0.085),
                    rng.uniform(0.022, 0.045),
                    rng.uniform(0.0, math.pi),
                    col_c,
                )
        else:
            # Fine-scale delicate flower panicle (110 tiny varied petals/florets, soft organic edge!)
            # First paint subtle deep-shaded inner calyx / twig specks
            dark_core = (base_rgb[0] * 0.55, base_rgb[1] * 0.55, base_rgb[2] * 0.55)
            for _ in range(28):
                rc = math.sqrt(rng.uniform(0.01, 0.52))
                th = rng.uniform(0.0, math.tau)
                _paint_ellipse(
                    math.cos(th) * rc * 0.75,
                    math.sin(th) * rc * 0.75,
                    rng.uniform(0.045, 0.09),
                    rng.uniform(0.030, 0.065),
                    rng.uniform(0.0, math.pi),
                    dark_core,
                )
            for _ in range(108):
                rc = math.sqrt(rng.uniform(0.01, 0.80))
                th = rng.uniform(0.0, math.tau)
                cx = math.cos(th) * rc * 0.84
                cy = math.sin(th) * rc * 0.84
                t = float(rng.uniform(0.0, 1.0))
                if accent_rgb is not None and rng.uniform(0.0, 1.0) < 0.24:
                    c_src = accent_rgb
                else:
                    c_src = (
                        base_rgb[0] * (1.0 - t) + tip_rgb[0] * t,
                        base_rgb[1] * (1.0 - t) + tip_rgb[1] * t,
                        base_rgb[2] * (1.0 - t) + tip_rgb[2] * t,
                    )
                _paint_ellipse(
                    cx, cy,
                    rng.uniform(0.038, 0.088),
                    rng.uniform(0.024, 0.056),
                    rng.uniform(0.0, math.pi),
                    c_src,
                    shade_pow=0.9,
                )

        png_p = save_np_png_rgba(arr, key)

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(png_p, check_existing=True)
    tex.image.colorspace_settings.name = "sRGB"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.56
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = 0.25
    if "Subsurface Scale" in bsdf.inputs:
        bsdf.inputs["Subsurface Scale"].default_value = 0.04
    if hasattr(mat, "blend_method"):
        mat.blend_method = "CLIP"
    if hasattr(mat, "alpha_threshold"):
        mat.alpha_threshold = 0.45
    mat.use_backface_culling = False
    return mat


def add_leaf_card_cluster(bm, center, radius, card_count=18, card_size=0.80, seed=7, flatten_z=0.58):
    rng = np.random.default_rng(seed)
    uv_layer = bm.loops.layers.uv.verify()
    cx, cy, cz = center
    for _ in range(card_count):
        theta = rng.uniform(0.0, math.tau)
        rad = radius * math.sqrt(rng.uniform(0.04, 1.0))
        px = cx + math.cos(theta) * rad
        py = cy + math.sin(theta) * rad
        pz = cz + rng.uniform(-radius * flatten_z * 0.55, radius * flatten_z * 0.65)

        rot = Euler(
            (rng.uniform(-0.95, 0.95), rng.uniform(-0.95, 0.95), rng.uniform(0.0, math.tau)),
            "XYZ",
        ).to_matrix()
        hs = card_size * rng.uniform(0.68, 1.20) * 0.5
        corners = [
            Vector((-hs, 0.0, -hs)),
            Vector((hs, 0.0, -hs)),
            Vector((hs, 0.0, hs)),
            Vector((-hs, 0.0, hs)),
        ]
        verts = [bm.verts.new(Vector((px, py, pz)) + (rot @ c)) for c in corners]
        f = bm.faces.new(verts)
        for loop, uv in zip(f.loops, [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]):
            loop[uv_layer].uv = uv


def build_jacaranda_tree(col, name, base_xy, height=6.6, crown_r=3.3, seed=42, base_z=0.18):
    """
    Realistic Harare Jacaranda mimosifolia using real scanned PolyHaven `bark_furrowed`,
    organic gnarled multi-fork limbs & tertiary twigs, and fine-scale translucent 3-tone blossom cards!
    """
    rng = np.random.default_rng(seed)
    bark_mat = make_jacaranda_bark_pbr("jacaranda_bark_pbr", seed=23)
    mat_violet_deep = make_leaf_card_material(
        "jacaranda_violet_deep",
        base_rgb=(0.24, 0.14, 0.52),
        tip_rgb=(0.44, 0.30, 0.76),
        accent_rgb=(0.58, 0.44, 0.86),
        seed=101,
        style="blossom",
    )
    mat_lilac_bright = make_leaf_card_material(
        "jacaranda_lilac_bright",
        base_rgb=(0.46, 0.34, 0.78),
        tip_rgb=(0.72, 0.60, 0.92),
        accent_rgb=(0.82, 0.74, 0.96),
        seed=107,
        style="blossom",
    )
    mat_fern_green = make_leaf_card_material(
        "jacaranda_fern_fronds",
        base_rgb=(0.12, 0.30, 0.11),
        tip_rgb=(0.26, 0.46, 0.18),
        seed=113,
        style="bipinnate",
    )

    bx, by = base_xy
    bm_t = bmesh.new()

    p0 = Vector((bx, by, base_z))
    p1 = Vector((bx + rng.uniform(-0.10, 0.10), by + rng.uniform(-0.10, 0.10), base_z + height * 0.14))
    p2 = Vector((p1.x + rng.uniform(-0.16, 0.16), p1.y + rng.uniform(-0.16, 0.16), base_z + height * 0.30))
    p3 = Vector((p2.x + rng.uniform(-0.14, 0.14), p2.y + rng.uniform(-0.14, 0.14), base_z + height * 0.44))

    add_beam_between(bm_t, p0, p1, 0.34, 0.25, segments=10)
    add_beam_between(bm_t, p1, p2, 0.25, 0.20, segments=10)
    add_beam_between(bm_t, p2, p3, 0.20, 0.16, segments=10)

    for r_i in range(4):
        ra = (r_i / 4.0) * math.tau + rng.uniform(-0.3, 0.3)
        r_tip = Vector((bx + math.cos(ra) * 0.56, by + math.sin(ra) * 0.56, base_z + 0.03))
        r_top = Vector((bx + math.cos(ra) * 0.15, by + math.sin(ra) * 0.15, base_z + 0.55))
        add_beam_between(bm_t, r_tip, r_top, 0.06, 0.13, segments=6)

    canopy_tips = []
    inner_nodes = []
    for i in range(5):
        ang = (i / 5.0) * math.tau + (seed % 7) * 0.27 + rng.uniform(-0.18, 0.18)
        tilt = rng.uniform(0.46, 0.72)
        b_len = height * rng.uniform(0.24, 0.30)
        mid_pt = p3 + Vector((
            math.cos(ang) * math.sin(tilt) * b_len,
            math.sin(ang) * math.sin(tilt) * b_len,
            math.cos(tilt) * b_len,
        ))
        add_beam_between(bm_t, p3, mid_pt, 0.13, 0.085, segments=8)
        inner_nodes.append(mid_pt)

        for j in range(3):
            sub_ang = ang + (j - 1) * 0.56 + rng.uniform(-0.20, 0.20)
            sub_tilt = rng.uniform(0.50, 0.94)
            s_len = height * rng.uniform(0.18, 0.28)
            tip_pt = mid_pt + Vector((
                math.cos(sub_ang) * math.sin(sub_tilt) * s_len,
                math.sin(sub_ang) * math.sin(sub_tilt) * s_len,
                math.cos(sub_tilt) * s_len,
            ))
            add_beam_between(bm_t, mid_pt, tip_pt, 0.075, 0.032, segments=6)
            canopy_tips.append(tip_pt)

    finalize_bmesh(bm_t, f"{name}_trunk", bark_mat, col, uv_scale=0.95, smooth=True)

    bm_deep = bmesh.new()
    bm_bright = bmesh.new()
    bm_green = bmesh.new()

    for idx, tip in enumerate(canopy_tips):
        add_leaf_card_cluster(bm_deep, tip, radius=crown_r * 0.36, card_count=11, card_size=0.78, seed=seed + idx * 11)
        add_leaf_card_cluster(
            bm_bright, tip + Vector((0.0, 0.0, 0.22)),
            radius=crown_r * 0.34, card_count=10, card_size=0.74, seed=seed + 300 + idx * 13,
        )
        if idx % 2 == 0:
            add_leaf_card_cluster(
                bm_green, tip + Vector((0.0, 0.0, -0.20)),
                radius=crown_r * 0.30, card_count=7, card_size=0.72, seed=seed + 600 + idx * 7,
            )

    for idx, node in enumerate(inner_nodes):
        add_leaf_card_cluster(
            bm_green, node + Vector((0.0, 0.0, 0.18)),
            radius=crown_r * 0.34, card_count=8, card_size=0.76, seed=seed + 800 + idx * 17,
        )

    top_c = Vector((bx, by, base_z + height * 0.89))
    add_leaf_card_cluster(bm_deep, top_c, radius=crown_r * 0.54, card_count=16, card_size=0.88, seed=seed + 911)
    add_leaf_card_cluster(bm_bright, top_c + Vector((0, 0, 0.26)), radius=crown_r * 0.52, card_count=16, card_size=0.84, seed=seed + 977)

    for bm_c, suffix, mat in (
        (bm_deep, "canopy_violet", mat_violet_deep),
        (bm_bright, "canopy_lilac", mat_lilac_bright),
        (bm_green, "canopy_fronds", mat_fern_green),
    ):
        mesh = bpy.data.meshes.new(f"{name}_{suffix}")
        bm_c.to_mesh(mesh)
        bm_c.free()
        obj = bpy.data.objects.new(f"{name}_{suffix}", mesh)
        obj.data.materials.append(mat)
        link_obj(obj, col)


# ---------------------------------------------------------------------------
# Export, Cycles AO Injection & Photoreal Southern African HDRI Renderer
# ---------------------------------------------------------------------------

def _join_loc07_by_material():
    bpy.context.view_layer.update()
    groups = {}
    for obj in list(bpy.data.objects):
        if obj.type != "MESH" or obj.data is None:
            continue
        if len(obj.data.materials) != 1 or obj.data.materials[0] is None:
            continue
        mname = obj.data.materials[0].name
        groups.setdefault(mname, []).append(obj)
    for mname, objs in groups.items():
        if len(objs) < 2:
            continue
        mat = objs[0].data.materials[0]
        bm = bmesh.new()
        for o in objs:
            if len(o.data.polygons) == 0:
                continue
            bm_s = bmesh.new()
            bm_s.from_mesh(o.data)
            bmesh.ops.transform(bm_s, matrix=o.matrix_world, verts=bm_s.verts)
            tm = bpy.data.meshes.new("_loc07_m")
            bm_s.to_mesh(tm)
            bm_s.free()
            bm.from_mesh(tm)
            bpy.data.meshes.remove(tm)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0008)
        nm = bpy.data.meshes.new(f"Merged_{mname}")
        bm.to_mesh(nm)
        bm.free()
        nm.materials.append(mat)
        no = bpy.data.objects.new(f"Merged_{mname}", nm)
        bpy.context.scene.collection.objects.link(no)
        for o in objs:
            old_m = o.data
            bpy.data.objects.remove(o, do_unlink=True)
            if old_m and old_m.users == 0:
                bpy.data.meshes.remove(old_m)


def export_glb(out_path, max_mb=2.38):
    """Exports pure-core glTF 2.0 binary with compact embedded textures (strictly <= 2.38 MB)."""
    _join_loc07_by_material()
    missing = []
    total_tris = 0
    mesh_count = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            mesh_count += 1
            if len(obj.data.materials) == 0 or any(m is None for m in obj.data.materials):
                missing.append(obj.name)
            obj.data.calc_loop_triangles()
            total_tris += len(obj.data.loop_triangles)
    if missing:
        raise RuntimeError(f"Meshes missing materials: {missing}")

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_image_format="AUTO",
        export_jpeg_quality=66,
        export_lights=False,
        export_cameras=False,
    )
    size_bytes = os.path.getsize(out_path)
    size_mb = size_bytes / (1024.0 * 1024.0)
    print(f"[LOC07_EXPORT] {os.path.basename(out_path)} | {size_mb:.3f} MB ({size_bytes} B) | {total_tris} tris | {mesh_count} meshes")
    if size_mb > max_mb:
        raise RuntimeError(f"GLB size {size_mb:.3f} MB exceeds {max_mb:.2f} MB limit: {out_path}")
    return size_bytes, total_tris


def inject_cycles_ao_to_materials(distance=0.7, strength=0.38):
    """
    Injects Cycles raytraced Ambient Occlusion (`ShaderNodeAmbientOcclusion`, dist=0.7m)
    multiplied into Base Color AFTER GLB export, grounding every architectural crevice!
    """
    skip_tokens = ("glass", "sheer", "water", "led", "lamp", "shade", "lcd", "letter", "cross", "cards", "jacaranda_violet", "jacaranda_lilac", "jacaranda_fern", "bougainvillea", "ferns", "greenery")
    for mat in bpy.data.materials:
        if not mat.use_nodes or mat.node_tree is None:
            continue
        lname = mat.name.lower()
        if any(tok in lname for tok in skip_tokens):
            continue
        nt = mat.node_tree
        bsdf = None
        for nd in nt.nodes:
            if nd.type == "BSDF_PRINCIPLED":
                bsdf = nd
                break
        if bsdf is None:
            continue
        if bsdf.inputs["Alpha"].is_linked or bsdf.inputs["Alpha"].default_value < 0.99:
            continue
        if bsdf.inputs["Emission Strength"].default_value > 0.25:
            continue
        bc_in = bsdf.inputs["Base Color"]
        ao_node = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao_node.samples = 16
        ao_node.inputs["Distance"].default_value = distance
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = strength
        if bc_in.is_linked:
            src_sock = bc_in.links[0].from_socket
            nt.links.remove(bc_in.links[0])
            nt.links.new(src_sock, mix.inputs[6])
        else:
            mix.inputs[6].default_value = tuple(bc_in.default_value)
        nt.links.new(ao_node.outputs["Color"], mix.inputs[7])
        nt.links.new(mix.outputs[2], bc_in)


def add_harare_preview_site(col, plaza_half_x=16.0, plaza_half_y=11.0, mode="avondale"):
    """
    Adds rich continuous Harare urban/suburban context AFTER GLB export so Cycles renders
    have ZERO flat blank grey walls, ZERO empty horizon cutoffs, and ZERO grey ramps outside windows!
    """
    mat_asphalt = make_fp07_pbr_material(
        "prev_asphalt", "asphalt_worn", grade_key="prev_asp",
        gain=1.08, lift=0.04, tint=(1.03, 0.99, 0.93), normal_strength=0.85, rough_clamp=(0.64, 0.95)
    )
    mat_grass = make_fp07_pbr_material(
        "prev_grass", "grass_lawn", grade_key="prev_grs",
        gain=1.02, tint=(0.94, 1.04, 0.84), normal_strength=0.75, rough_clamp=(0.72, 0.96)
    )
    mat_kerb = make_fp07_pbr_material(
        "prev_kerb", "concrete_raw", grade_key="prev_krb",
        gain=1.30, lift=0.12, tint=(1.02, 0.99, 0.92), normal_strength=0.65
    )
    mat_paint = make_pbr_solid("prev_road_paint", (0.86, 0.84, 0.78), roughness=0.72)
    mat_ctx_brick = make_fp07_pbr_material(
        "prev_ctx_brick", "brick_red", grade_key="prev_brk",
        gain=1.06, tint=(1.02, 0.94, 0.88), normal_strength=0.85
    )
    mat_ctx_plaster = make_fp07_pbr_material(
        "prev_ctx_plaster", "plaster_stucco", grade_key="prev_pls",
        target_mean=(0.86, 0.82, 0.74), detail_strength=0.45, normal_strength=0.45
    )
    mat_ctx_roof_terra = make_terracotta_tile_pbr("prev_ctx_roof_terra", brown_variant=False)
    mat_ctx_roof_brown = make_terracotta_tile_pbr("prev_ctx_roof_brown", brown_variant=True)
    mat_pole_wood = make_mukwa_wood_pbr("prev_utility_pole", base_rgb=(0.18, 0.12, 0.08), roughness=0.78)
    mat_wire = make_pbr_solid("prev_overhead_wire", (0.06, 0.06, 0.07), roughness=0.45, metallic=0.6)
    mat_ctx_glass = make_pbr_solid("prev_ctx_dark_window", (0.06, 0.09, 0.12), roughness=0.06, metallic=0.12)
    mat_ctx_trim = make_pbr_solid("prev_ctx_white_trim", (0.90, 0.89, 0.85), roughness=0.55)
    mat_hedge = make_leaf_card_material(
        "prev_garden_hedge", base_rgb=(0.10, 0.28, 0.10), tip_rgb=(0.24, 0.48, 0.16), seed=89, style="bipinnate"
    )
    mat_boug = make_leaf_card_material(
        "prev_garden_boug", base_rgb=(0.70, 0.08, 0.36), tip_rgb=(0.94, 0.24, 0.56), accent_rgb=(0.98, 0.48, 0.72), seed=97, style="blossom"
    )

    # Large Harare suburban lawn/ground plane
    bm_g = bmesh.new()
    add_box(bm_g, (0.0, 0.0, -0.06), (220.0, 220.0, 0.10))
    finalize_bmesh(bm_g, "PreviewSite_HighveldGrass", mat_grass, col, uv_scale=0.16)

    if mode == "avondale":
        # Continuous King George Rd tarmac street & parking apron
        bm_a = bmesh.new()
        add_box(bm_a, (0.0, -24.5, -0.005), (180.0, 27.5, 0.06))
        add_box(bm_a, (-34.0, 4.0, -0.008), (38.0, 48.0, 0.06))
        add_box(bm_a, (34.0, 4.0, -0.008), (38.0, 48.0, 0.06))
        finalize_bmesh(bm_a, "PreviewSite_KingGeorgeAsphalt", mat_asphalt, col, uv_scale=0.22)

        bm_k = bmesh.new()
        add_box(bm_k, (0.0, -11.12, 0.07), (180.0, 0.34, 0.16))
        add_box(bm_k, (0.0, -37.8, 0.07), (180.0, 0.34, 0.16))
        finalize_bmesh(bm_k, "PreviewSite_RoadKerbs", mat_kerb, col, uv_scale=0.45)

        # Weathered white road lane dashes & angled parking bay markings
        bm_p = bmesh.new()
        for dx in range(-54, 58, 6):
            add_box(bm_p, (float(dx), -24.5, 0.03), (2.8, 0.16, 0.01))
        for px in range(-15, 18, 3):
            add_box(bm_p, (float(px), -14.2, 0.03), (0.11, 4.4, 0.01))
        finalize_bmesh(bm_p, "PreviewSite_RoadMarkings", mat_paint, col)

        # Continuous Harare Avondale neighboring commercial blocks on BOTH West & East flanks
        # (replaces the blank flat wall/void seen in v2!)
        bm_cb = bmesh.new()
        bm_cp = bmesh.new()
        bm_cw = bmesh.new()
        bm_ct = bmesh.new()
        bm_cr_t = bmesh.new()
        bm_cr_b = bmesh.new()

        # West neighboring Avondale shop block (X in [-38, -16], Y in [2.5, 13.5])
        add_box(bm_cb, (-27.0, 8.0, 2.85), (21.0, 10.5, 5.7))
        add_box(bm_cp, (-27.0, 2.55, 4.65), (21.4, 0.45, 1.45))  # upper fascia band
        add_box(bm_ct, (-27.0, 2.35, 3.85), (21.6, 0.65, 0.22))  # awning lintel
        for sx in (-34.0, -29.5, -25.0, -20.5):
            add_box(bm_cw, (sx, 2.72, 1.95), (3.4, 0.18, 2.6))
            add_box(bm_ct, (sx, 2.68, 0.58), (3.6, 0.28, 0.12))
        add_pitched_roof_hip_uv(bm_cr_b, -27.0, 8.0, 5.7, 21.0, 10.5, 2.4, overhang=0.6)

        # Far-West Avondale office/shops continuing down King George Rd
        add_box(bm_cp, (-48.0, 10.0, 3.6), (18.0, 12.0, 7.2))
        add_pitched_roof_hip_uv(bm_cr_t, -48.0, 10.0, 7.2, 18.0, 12.0, 2.3, overhang=0.6)

        # East neighboring Avondale retail annex (X in [16.5, 38], Y in [3.0, 14.0])
        add_box(bm_cb, (27.5, 8.5, 3.1), (20.5, 10.8, 6.2))
        add_box(bm_cp, (27.5, 2.95, 4.95), (20.9, 0.45, 1.45))
        for sx in (20.5, 25.0, 29.5, 34.0):
            add_box(bm_cw, (sx, 3.08, 2.05), (3.4, 0.18, 2.7))
        add_pitched_roof_hip_uv(bm_cr_t, 27.5, 8.5, 6.2, 20.5, 10.8, 2.4, overhang=0.6)

        # Mid-distant Harare suburban roofs behind Avondale Centre so horizon is rich & continuous
        add_box(bm_cp, (-12.0, 28.0, 4.2), (24.0, 12.0, 8.4))
        add_pitched_roof_hip_uv(bm_cr_b, -12.0, 28.0, 8.4, 24.0, 12.0, 2.6, overhang=0.6)
        add_box(bm_cb, (18.0, 30.0, 3.8), (22.0, 11.0, 7.6))
        add_pitched_roof_hip_uv(bm_cr_t, 18.0, 30.0, 7.6, 22.0, 11.0, 2.4, overhang=0.6)

        finalize_bmesh(bm_cb, "PreviewSite_ContextBrick", mat_ctx_brick, col, uv_scale=0.38)
        finalize_bmesh(bm_cp, "PreviewSite_ContextPlaster", mat_ctx_plaster, col, uv_scale=0.35)
        finalize_bmesh(bm_cw, "PreviewSite_ContextWindows", mat_ctx_glass, col)
        finalize_bmesh(bm_ct, "PreviewSite_ContextTrim", mat_ctx_trim, col)
        finalize_bmesh(bm_cr_t, "PreviewSite_ContextRoofsTerra", mat_ctx_roof_terra, col, preserve_uvs=True)
        finalize_bmesh(bm_cr_b, "PreviewSite_ContextRoofsBrown", mat_ctx_roof_brown, col, preserve_uvs=True)

        # Roadside timber ZESA utility poles + sagging overhead power wires!
        bm_poles = bmesh.new()
        bm_wires = bmesh.new()
        pole_xs = (-38.0, -18.5, 18.5, 38.0)
        pole_y = -10.4
        for px in pole_xs:
            add_cone(bm_poles, (px, pole_y, 4.2), 0.14, 0.10, 8.4, segments=8)
            add_box(bm_poles, (px, pole_y, 7.95), (1.35, 0.12, 0.12))
            add_box(bm_poles, (px, pole_y, 7.45), (1.05, 0.10, 0.10))
        for i in range(len(pole_xs) - 1):
            x0, x1 = pole_xs[i], pole_xs[i + 1]
            for wy_off, wz_base in ((-0.45, 7.98), (0.45, 7.98), (0.0, 7.48)):
                segs = 8
                pts = []
                for s in range(segs + 1):
                    t = s / float(segs)
                    sag = 0.58 * 4.0 * t * (1.0 - t)
                    pts.append(Vector((x0 + (x1 - x0) * t, pole_y + wy_off, wz_base - sag)))
                for s in range(segs):
                    add_beam_between(bm_wires, pts[s], pts[s + 1], 0.012, 0.012, segments=4)
        finalize_bmesh(bm_poles, "PreviewSite_ZESAPoles", mat_pole_wood, col, smooth=True)
        finalize_bmesh(bm_wires, "PreviewSite_ZESAWires", mat_wire, col)

        # Continuous Harare Jacaranda treeline framing East, West, and rear horizon!
        build_jacaranda_tree(col, "PreviewSite_Jac_W1", (-21.0, -2.5), height=7.2, crown_r=3.6, seed=223, base_z=0.0)
        build_jacaranda_tree(col, "PreviewSite_Jac_W2", (-32.0, -5.0), height=7.6, crown_r=3.8, seed=229, base_z=0.0)
        build_jacaranda_tree(col, "PreviewSite_Jac_E1", (21.5, -1.5), height=7.0, crown_r=3.5, seed=211, base_z=0.0)
        build_jacaranda_tree(col, "PreviewSite_Jac_Bg1", (-18.0, 18.0), height=8.8, crown_r=4.2, seed=233, base_z=0.0)
        build_jacaranda_tree(col, "PreviewSite_Jac_Bg2", (4.0, 21.0), height=9.2, crown_r=4.4, seed=239, base_z=0.0)
        build_jacaranda_tree(col, "PreviewSite_Jac_Bg3", (22.0, 19.0), height=8.6, crown_r=4.1, seed=241, base_z=0.0)
    else:
        # SUNLIT HARARE GARDEN EXTERIOR OUTSIDE MAI MOYO'S WINDOWS (ZERO ugly grey ramps!)
        # 1. Lush green garden hedge along North & West garden borders + flowering bougainvillea
        bm_hdg = bmesh.new()
        bm_bg = bmesh.new()
        for hx in (-5.2, -3.6, -2.0, -0.4, 1.2, 2.8, 4.4):
            add_leaf_card_cluster(bm_hdg, (hx, 8.8, 1.05), radius=1.10, card_count=16, card_size=0.68, seed=401 + int(hx * 7), flatten_z=0.82)
            if int(abs(hx * 10)) % 3 == 0:
                add_leaf_card_cluster(bm_bg, (hx, 8.5, 1.45), radius=0.72, card_count=10, card_size=0.56, seed=501 + int(hx * 7))
        for hy in (-2.5, -0.8, 0.8, 2.4, 4.2, 6.0):
            add_leaf_card_cluster(bm_hdg, (-9.4, hy, 1.05), radius=1.05, card_count=16, card_size=0.66, seed=441 + int(hy * 7), flatten_z=0.82)
            if int(abs(hy * 10)) % 2 == 0:
                add_leaf_card_cluster(bm_bg, (-9.0, hy, 1.42), radius=0.68, card_count=9, card_size=0.52, seed=541 + int(hy * 7))

        # Subtle leafy garden shrub right outside the North window sill edge (lower corner, not blocking light!)
        add_leaf_card_cluster(bm_hdg, (-1.85, 5.4, 0.95), radius=0.72, card_count=12, card_size=0.52, seed=481)
        add_leaf_card_cluster(bm_bg, (1.85, 5.5, 1.15), radius=0.62, card_count=10, card_size=0.48, seed=581)

        for bm_c, nm, mt in ((bm_hdg, "PreviewSite_GardenHedge", mat_hedge), (bm_bg, "PreviewSite_GardenBougainvillea", mat_boug)):
            m = bpy.data.meshes.new(nm)
            bm_c.to_mesh(m)
            bm_c.free()
            o = bpy.data.objects.new(nm, m)
            o.data.materials.append(mt)
            link_obj(o, col)

        # 2. Low sunlit red-brick Harare garden boundary wall behind hedge + Neighboring Garden Flat Cottage!
        bm_nb_brk = bmesh.new()
        bm_nb_trm = bmesh.new()
        bm_nb_win = bmesh.new()
        bm_nb_rf = bmesh.new()

        # Low garden perimeter brick wall (height 1.55m behind the lush hedge so neighboring roof & blue sky shine over it!)
        add_box(bm_nb_brk, (0.0, 9.8, 0.78), (28.0, 0.28, 1.56))
        add_box(bm_nb_brk, (-10.4, 1.0, 0.78), (0.28, 22.0, 1.56))

        # Neighboring red-brick Harare garden flat cottage visible cleanly across the North garden! (Y = 16.5)
        add_box(bm_nb_brk, (1.2, 16.8, 1.65), (12.0, 6.8, 3.3))
        add_box(bm_nb_trm, (1.2, 13.35, 3.22), (12.4, 0.25, 0.22))
        for wx in (-2.4, 1.2, 4.6):
            add_box(bm_nb_trm, (wx, 13.38, 1.85), (1.75, 0.14, 1.22))
            add_box(bm_nb_win, (wx, 13.35, 1.85), (1.58, 0.10, 1.06))
        add_pitched_roof_hip_uv(bm_nb_rf, 1.2, 16.8, 3.30, 12.0, 6.8, 2.25, overhang=0.60, uv_scale=0.52)

        # Neighboring red-brick Harare cottage visible across the West garden! (X = -17.8)
        add_box(bm_nb_brk, (-18.2, 1.8, 1.65), (7.0, 11.5, 3.3))
        add_box(bm_nb_trm, (-14.65, 1.8, 3.22), (0.25, 11.9, 0.22))
        for wy in (-1.4, 1.8, 4.8):
            add_box(bm_nb_trm, (-14.68, wy, 1.85), (0.14, 1.75, 1.22))
            add_box(bm_nb_win, (-14.65, wy, 1.85), (0.10, 1.58, 1.06))
        add_pitched_roof_hip_uv(bm_nb_rf, -18.2, 1.8, 3.30, 7.0, 11.5, 2.25, overhang=0.60, uv_scale=0.52)

        finalize_bmesh(bm_nb_brk, "PreviewSite_NeighborCottageBrick", mat_ctx_brick, col, uv_scale=0.45)
        finalize_bmesh(bm_nb_trm, "PreviewSite_NeighborCottageTrim", mat_ctx_trim, col)
        finalize_bmesh(bm_nb_win, "PreviewSite_NeighborCottageWindows", mat_ctx_glass, col)
        finalize_bmesh(bm_nb_rf, "PreviewSite_NeighborCottageRoofs", mat_ctx_roof_terra, col, preserve_uvs=True)

        # 3. Blooming purple Harare Jacarandas framing the upper garden view outside BOTH windows!
        # Positioned carefully so golden sunbeams still stream directly through windows onto the parquet floor!
        build_jacaranda_tree(col, "PreviewSite_GardenJac_N1", (-3.8, 10.6), height=6.4, crown_r=3.4, seed=307, base_z=0.0)
        build_jacaranda_tree(col, "PreviewSite_GardenJac_N2", (4.8, 11.2), height=6.8, crown_r=3.5, seed=311, base_z=0.0)
        build_jacaranda_tree(col, "PreviewSite_GardenJac_W1", (-11.6, 4.8), height=6.4, crown_r=3.3, seed=313, base_z=0.0)
        build_jacaranda_tree(col, "PreviewSite_GardenJac_W2", (-12.2, -3.6), height=6.2, crown_r=3.1, seed=317, base_z=0.0)


def render_cycles_agx_preview(
    out_png,
    cam_loc,
    cam_target,
    lens=32.0,
    samples=56,
    res_x=1280,
    res_y=720,
    sun_elev_deg=28.0,
    sun_azim_deg=134.0,
    exposure=-0.20,
    sky_strength=1.0,
    hdri_path=None,
    hdri_rot_deg=0.0,
    add_sun_lamp=False,
    sun_energy=3.2,
    sun_color=(1.0, 0.92, 0.78),
    sun_angle_deg=1.1,
    look="AgX - Medium High Contrast",
    fstop=7.1,
    glare_threshold=1.8,
    glare_mix=-0.65,
    ao_distance=0.7,
    ao_strength=0.36,
    interior_lights=None,
):
    """
    Renders a photoreal 1280x720 Cycles AgX preview using real Southern African HDRI skies,
    raytraced Ambient Occlusion crevice grounding, physical camera DoF, and subtle FOG_GLOW glare!
    """
    # Inject Cycles AO into architectural materials (purely for Cycles preview — GLB already exported!)
    if ao_strength > 0.0:
        inject_cycles_ao_to_materials(distance=ao_distance, strength=ao_strength)

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 10
    scene.cycles.diffuse_bounces = 5
    scene.cycles.glossy_bounces = 4
    scene.cycles.transmission_bounces = 6
    scene.cycles.transparent_max_bounces = 12
    scene.cycles.sample_clamp_indirect = 8.0

    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = look
    except Exception:
        try:
            scene.view_settings.look = "AgX - Punchy"
        except Exception:
            scene.view_settings.look = "None"
    scene.view_settings.exposure = exposure

    # World: Real Southern African HDRI Sky (fallback to Nishita if missing)
    world = bpy.data.worlds.new("LOC07_PreviewWorld_v3")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out_w = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = sky_strength

    if hdri_path and os.path.exists(hdri_path):
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(hdri_rot_deg))
        env = nt.nodes.new("ShaderNodeTexEnvironment")
        env.image = bpy.data.images.load(hdri_path, check_existing=True)
        nt.links.new(tc.outputs["Generated"], mp.inputs["Vector"])
        nt.links.new(mp.outputs["Vector"], env.inputs["Vector"])
        nt.links.new(env.outputs["Color"], bg.inputs["Color"])
    else:
        sky = nt.nodes.new("ShaderNodeTexSky")
        sky.sky_type = "NISHITA"
        sky.sun_disc = True
        sky.sun_elevation = math.radians(sun_elev_deg)
        sky.sun_rotation = math.radians(sun_azim_deg)
        sky.altitude = 1483.0
        sky.air_density = 1.05
        sky.dust_density = 1.15
        nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out_w.inputs["Surface"])

    # Optional crisp directional Southern African Sun lamp synced to raking angle
    if add_sun_lamp:
        sdata = bpy.data.lights.new("Harare_Afternoon_Sun", type="SUN")
        sdata.energy = sun_energy
        sdata.color = sun_color
        sdata.angle = math.radians(sun_angle_deg)
        sobj = bpy.data.objects.new("Harare_Afternoon_Sun", sdata)
        # Convert elevation & azimuth into a pointing direction
        el = math.radians(sun_elev_deg)
        az = math.radians(sun_azim_deg)
        sun_dir = Vector((math.cos(el) * math.sin(az), math.cos(el) * math.cos(az), math.sin(el)))
        sobj.rotation_euler = (-sun_dir).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(sobj)

    # Practical / Architectural Interior Lights (never exported to GLB)
    if interior_lights:
        for idx, linfo in enumerate(interior_lights):
            ldata = bpy.data.lights.new(f"preview_light_{idx}", type=linfo.get("type", "POINT"))
            ldata.energy = linfo.get("energy", 120.0)
            ldata.color = linfo.get("color", (1.0, 0.88, 0.70))
            if ldata.type == "POINT":
                ldata.shadow_soft_size = linfo.get("radius", 0.30)
            elif ldata.type == "AREA":
                ldata.shape = linfo.get("shape", "RECTANGLE")
                ldata.size = linfo.get("size", 1.8)
                if ldata.shape == "RECTANGLE":
                    ldata.size_y = linfo.get("size_y", 0.8)
                if "spread_deg" in linfo and hasattr(ldata, "spread"):
                    ldata.spread = math.radians(linfo["spread_deg"])
            lobj = bpy.data.objects.new(f"preview_light_{idx}", ldata)
            lobj.location = Vector(linfo["loc"])
            if "rot" in linfo:
                lobj.rotation_euler = Euler(linfo["rot"], "XYZ")
            elif "target" in linfo:
                d = Vector(linfo["target"]) - Vector(linfo["loc"])
                lobj.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
            scene.collection.objects.link(lobj)

    # Physical Camera with subtle realistic Depth of Field
    cam_data = bpy.data.cameras.new("LOC07_PreviewCam")
    cam_data.lens = lens
    cam_data.sensor_width = 36.0
    cam_data.clip_start = 0.08
    cam_data.clip_end = 400.0
    direction = Vector(cam_target) - Vector(cam_loc)
    if fstop is not None and fstop > 0.0:
        cam_data.dof.use_dof = True
        cam_data.dof.focus_distance = direction.length
        cam_data.dof.aperture_fstop = fstop

    cam_obj = bpy.data.objects.new("LOC07_PreviewCam", cam_data)
    cam_obj.location = Vector(cam_loc)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    # Subtle Photographic Compositor (FOG_GLOW glare on warm sunlight / lamp highlights!)
    scene.use_nodes = True
    cnt = scene.node_tree
    cnt.nodes.clear()
    rl = cnt.nodes.new("CompositorNodeRLayers")
    glare = cnt.nodes.new("CompositorNodeGlare")
    glare.glare_type = "FOG_GLOW"
    glare.quality = "HIGH"
    glare.threshold = glare_threshold
    glare.mix = glare_mix
    glare.size = 7
    comp = cnt.nodes.new("CompositorNodeComposite")
    cnt.links.new(rl.outputs["Image"], glare.inputs["Image"])
    cnt.links.new(glare.outputs["Image"], comp.inputs["Image"])

    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"[LOC07_PREVIEW] Rendered {res_x}x{res_y} ({samples} smp, f/{fstop}) -> {out_png}")
