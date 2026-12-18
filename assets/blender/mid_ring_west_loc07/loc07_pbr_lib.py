"""
LOC-07 Mid-Ring West (ZoneRoot_MidRingWest) — Shared Blender 4.3 Photorealistic PBR Library (v2)
------------------------------------------------------------------------------------------------
Provides:
  - Faithful color-managed cached repo PBR texture loader (no gamma corruption).
  - Pure-NumPy 512px seamless procedural PBR generators (Albedo + Height-to-Normal + Roughness)
    saved as compact JPEGs so every .glb stays crisp AND strictly <= 2.2 MB:
      * Spanish ribbed terracotta clay roof tiles (weathered kiln courses)
      * Rough dark furrowed Jacaranda bark with highveld lichen
      * Rhodesian Teak 45-deg herringbone parquet wood (specular varnished ~0.24)
      * Glazed cream ceramic kitchen floor tiles & subway backsplash tiles
      * Woven Zimbabwean geometric area rug, upholstery/curtain linen, Mukwa wood,
        Zimbabwean Nero granite, HDPE shade cloth, Roman-numeral antique clock dial,
        artistic framed Harare prints, and crisp 5kVA Solar inverter telemetry LCD.
  - Crystal-clear `shopfront_glass` (Alpha=0.08, IOR=1.12, Roughness=0.03).
  - Crisp 3D extruded `DejaVuSans-Bold.ttf` architectural signage on framed fascia boards.
  - Slope-aligned UV pitched hip & curved/flared octagonal roof builders.
  - Organic multi-fork crooked Jacaranda trees with furrowed bark + 3-tone botanical leaf cards.
  - 1280x720 Cycles AgX (36-sample denoised) preview renderer + grounded Harare preview site.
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
OUT_MODEL_DIR = os.path.join(REPO_ROOT, "assets", "models", "mid_ring_west_loc07")
TEX_CACHE_DIR = "/tmp/loc07_pbr_tex_cache_v2"
PREVIEW_DIR = "/home/sprite/.gemini/antigravity-cli/brain/9af26cd0-32b4-47de-877f-a17744a102e2/scratch/loc07_v2_previews"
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
    """Maps world XY inside [x0..x1] x [y0..y1] cleanly to [0..1] x [0..1] UVs (ideal for woven rugs)."""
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
    if bevel_width > 0.0 and len(bm.edges) > 0 and len(bm.verts) <= 140:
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


def add_rounded_box(bm, center, size, bevel=0.05, segments=1, rot_euler=None):
    """Adds an individually beveled soft/rounded box into an existing bmesh."""
    tmp = bmesh.new()
    sx, sy, sz = size
    bmesh.ops.create_cube(tmp, size=1.0, matrix=Matrix.Diagonal((sx, sy, sz, 1.0)))
    if bevel >= 0.035 and max(sx, sy, sz) >= 0.35:
        bmesh.ops.bevel(
            tmp,
            geom=list(tmp.edges),
            offset=min(bevel, min(sx, sy, sz) * 0.42),
            segments=1,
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
    """Builds a smooth torus ring (ideal for clock brass bezels & decorative collars)."""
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
    """Creates a true semicircular arched wall spandrel (e.g. Westgate colonnade)."""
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
# Slope-Aligned UV Roof Builders (for Spanish Terracotta Clay Tiles)
# ---------------------------------------------------------------------------

def _assign_slope_uv_face(face, uv_layer, u_scale=0.45, v_scale=0.45):
    """Projects U along horizontal eave tangent and V up the roof slope."""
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
    """
    Creates a pitched hipped roof with true slope-aligned tile UVs on every face,
    plus optional half-barrel ridge & hip caps added to `ridge_bm`.
    """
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
    """Creates a pitched front awning roof slab with slope-aligned tile UVs."""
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
    """
    Builds a smooth bell-cast / curved flared octagonal roof (like the real Avondale Clock Pavilion).
    `profile_rings`: list of (radius, z_offset) from bottom eave up to apex.
    """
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

    # Bottom soffit cap
    if len(ring_verts[0]) == sides:
        faces.append(bm.faces.new(list(reversed(ring_verts[0]))))

    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for f in faces:
        _assign_slope_uv_face(f, uv_layer, u_scale=uv_scale, v_scale=uv_scale)

    # Half-barrel clay hip ribs running along all 8 octagonal corners!
    if ridge_bm is not None:
        for i in range(sides):
            for r_i in range(len(ring_pts) - 1):
                p0 = ring_pts[r_i][i]
                p1 = ring_pts[r_i + 1][0] if len(ring_pts[r_i + 1]) == 1 else ring_pts[r_i + 1][i]
                add_beam_between(ridge_bm, p0 + Vector((0, 0, 0.03)), p1 + Vector((0, 0, 0.03)), 0.075, 0.065, segments=6)


def add_beam_between(bm, p0, p1, r0, r1, segments=8):
    """Adds a tapered cylinder/pipe segment connecting 3D points p0 -> p1."""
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
# Color-Faithful JPEG / PNG Texture Caching (No AgX/Gamma Distortion!)
# ---------------------------------------------------------------------------

def _save_raw_image(img, dst_path, fmt="JPEG", quality=82):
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


def save_np_jpg(rgb_01, cache_key, quality=70):
    """Saves an HxWx3 float32 [0..1] array (top-to-bottom) as a compact raw-faithful JPEG."""
    quality = min(quality, 70)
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


def _get_cached_jpg(src_path, max_dim=512, quality=82):
    if not os.path.exists(src_path):
        return None
    rel_key = os.path.relpath(src_path, PBR_ROOT).replace("/", "_").replace("\\", "_")
    base_key = os.path.splitext(rel_key)[0]
    dst_path = os.path.join(TEX_CACHE_DIR, f"repo_{base_key}_{max_dim}_q{quality}.jpg")
    if os.path.exists(dst_path):
        return dst_path

    img = bpy.data.images.load(src_path, check_existing=False)
    img.colorspace_settings.name = "Non-Color"
    w, h = img.size[0], img.size[1]
    if w > max_dim or h > max_dim:
        scale = max_dim / float(max(w, h))
        img.scale(max(16, int(w * scale)), max(16, int(h * scale)))
    _save_raw_image(img, dst_path, fmt="JPEG", quality=quality)
    bpy.data.images.remove(img)
    return dst_path


# ---------------------------------------------------------------------------
# Fast Pure-NumPy Seamless Noise & Height-to-Normal Utilities
# ---------------------------------------------------------------------------

def tileable_noise(size, octaves, seed=42, aniso_x=1.0, aniso_y=1.0):
    """
    Generates seamless periodic multi-octave bilinear value noise in [0..1].
    `octaves`: list of (freq, weight) pairs.
    """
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
        # Smoothstep interpolation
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
    """Converts a tileable HxW height map [0..1] to an OpenGL tangent-space RGB normal map [0..1]."""
    dx = (np.roll(height_2d, -1, axis=1) - np.roll(height_2d, 1, axis=1)) * 0.5
    dy = (np.roll(height_2d, -1, axis=0) - np.roll(height_2d, 1, axis=0)) * 0.5
    # OpenGL normal: +X right, +Y up (since row 0 is top, -dy is +Y up)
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
    """Builds a Principled BSDF material backed by cached Harare repo PBR textures."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    folder = os.path.join(PBR_ROOT, rel_folder)
    eff_dim = min(max_dim, 256)
    alb_src = _get_cached_jpg(os.path.join(folder, albedo_file), max_dim=320, quality=72)
    nrm_src = _get_cached_jpg(os.path.join(folder, normal_file), max_dim=eff_dim, quality=68)
    rgh_src = (
        _get_cached_jpg(os.path.join(folder, roughness_file), max_dim=128, quality=70)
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


def make_shopfront_glass(name="shopfront_glass", tint=(0.86, 0.94, 0.97), alpha=0.08):
    """Crystal-clear architectural shopfront glass (Alpha=0.08, IOR=1.12) so lit interiors shine through."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (tint[0], tint[1], tint[2], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.03
    bsdf.inputs["Metallic"].default_value = 0.02
    bsdf.inputs["IOR"].default_value = 1.12
    bsdf.inputs["Alpha"].default_value = alpha
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.65
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    return mat


def make_water_material(name="fountain_water"):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.10, 0.44, 0.54, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.04
    bsdf.inputs["Metallic"].default_value = 0.06
    bsdf.inputs["IOR"].default_value = 1.33
    bsdf.inputs["Alpha"].default_value = 0.72
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    return mat


# ---------------------------------------------------------------------------
# High-Res Procedural 512px PBR Material Generators
# ---------------------------------------------------------------------------

def make_terracotta_tile_pbr(name="harare_terracotta_tiles", seed=17):
    """512px Spanish ribbed terracotta clay roof tiles (albedo + normal + weathered roughness)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"terracotta_v2_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_q82.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_q78.jpg")
    rgh_p = os.path.join(TEX_CACHE_DIR, f"{key}_rgh_q74.jpg")

    if not (os.path.exists(alb_p) and os.path.exists(nrm_p) and os.path.exists(rgh_p)):
        sz = 512
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        u = xx / float(sz)
        v = yy / float(sz)

        cols = 10  # barrel ribs across U
        rows = 8   # overlapping courses along V (eave -> ridge)
        col_f = u * cols
        row_f = v * rows
        col_i = np.floor(col_f).astype(np.int32)
        row_i = np.floor(row_f).astype(np.int32)
        cu = col_f - col_i  # 0..1 across barrel width
        rv = row_f - row_i  # 0..1 from overlap lip to top of tile

        # Scalloped Spanish barrel profile: high semicircular crown + deep water trough
        barrel = np.power(np.maximum(0.0, np.sin(cu * math.pi)), 0.72)
        # Overlap step ramp (tile rises slightly toward the bottom overlap lip, then drops sharply)
        course_ramp = 0.28 * (1.0 - rv)
        lip_shadow = np.clip((rv - 0.0) / 0.08, 0.0, 1.0)
        lip_drop = np.where(rv < 0.055, rv / 0.055, 1.0)

        # Fine clay surface grain & weather mottling
        clay_n = tileable_noise(sz, [(8, 0.45), (24, 0.30), (64, 0.25)], seed=seed)
        weather_n = tileable_noise(sz, [(4, 0.55), (12, 0.45)], seed=seed + 3)

        height = np.clip(0.15 + 0.58 * barrel * lip_drop + 0.22 * course_ramp * lip_drop + 0.05 * clay_n, 0.0, 1.0)
        nrm = height_to_normal(height, strength=6.5)

        # Per-tile kiln variation (burnt sienna, deep terracotta, warm clay ochre)
        rng = np.random.default_rng(seed)
        tile_var = rng.uniform(-1.0, 1.0, size=(rows, cols)).astype(np.float32)
        tile_hue = rng.uniform(-1.0, 1.0, size=(rows, cols)).astype(np.float32)
        tv = tile_var[row_i % rows, col_i % cols]
        th = tile_hue[row_i % rows, col_i % cols]

        # Base rich clay terracotta (NOT flat salmon plastic!)
        r = 0.54 + 0.07 * tv + 0.04 * th + 0.06 * (clay_n - 0.5)
        g = 0.21 + 0.035 * tv + 0.03 * th + 0.03 * (clay_n - 0.5)
        b = 0.11 + 0.02 * tv - 0.01 * th + 0.02 * (clay_n - 0.5)

        # Deepen troughs and overlap shadow lines for authentic crisp relief
        trough_ao = 0.62 + 0.38 * barrel
        lip_ao = 0.38 + 0.62 * lip_shadow
        ao = trough_ao * lip_ao

        # Subtle Harare dust / dark weathering streaks in valleys
        dust_mask = np.clip((weather_n - 0.52) * 2.2, 0.0, 1.0) * (1.0 - 0.65 * barrel)
        r = r * ao * (1.0 - 0.28 * dust_mask) + 0.26 * dust_mask * 0.28
        g = g * ao * (1.0 - 0.26 * dust_mask) + 0.22 * dust_mask * 0.26
        b = b * ao * (1.0 - 0.24 * dust_mask) + 0.18 * dust_mask * 0.24

        alb = np.stack((r, g, b), axis=-1)
        # Weathered roughness: smoother kiln-baked crowns (~0.56), dusty matte valleys (~0.88)
        rgh_val = np.clip(0.84 - 0.26 * barrel + 0.14 * dust_mask + 0.08 * (clay_n - 0.5), 0.48, 0.95)
        rgh_256 = rgh_val[::2, ::2]
        rgh_rgb = np.stack((rgh_256, rgh_256, rgh_256), axis=-1)

        alb_p = save_np_jpg(alb, f"{key}_alb", quality=82)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=78)
        rgh_p = save_np_jpg(rgh_rgb, f"{key}_rgh", quality=74)

    return _build_textured_pbr_mat(
        name,
        alb_p,
        normal_path=nrm_p,
        rough_path=rgh_p,
        base_rough=0.68,
        normal_strength=1.18,
    )


def make_jacaranda_bark_pbr(name="jacaranda_bark_pbr", seed=23):
    """512px rough dark furrowed Jacaranda bark (albedo + normal + roughness)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"jacbark_v2_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_q82.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_q78.jpg")
    rgh_p = os.path.join(TEX_CACHE_DIR, f"{key}_rgh_q74.jpg")

    if not (os.path.exists(alb_p) and os.path.exists(nrm_p) and os.path.exists(rgh_p)):
        sz = 512
        # Vertical deeply furrowed anisotropic bark ridges
        furrow_big = tileable_noise(sz, [(10, 0.55), (22, 0.30), (44, 0.15)], seed=seed, aniso_x=2.2, aniso_y=0.35)
        furrow_fine = tileable_noise(sz, [(28, 0.5), (64, 0.5)], seed=seed + 5, aniso_x=1.8, aniso_y=0.55)
        # Sharp dark cracks where furrow_big is low
        ridge = np.power(np.clip(furrow_big, 0.0, 1.0), 0.78)
        crack = np.clip((furrow_big - 0.28) / 0.18, 0.0, 1.0)
        scales = tileable_noise(sz, [(14, 0.6), (32, 0.4)], seed=seed + 11, aniso_x=0.8, aniso_y=1.6)
        height = np.clip(0.12 + 0.62 * ridge * crack + 0.18 * furrow_fine + 0.08 * scales, 0.0, 1.0)
        nrm = height_to_normal(height, strength=7.5)

        # Dark charcoal-grey-brown Jacaranda mimosifolia bark with subtle pale grey-green lichen patches
        lichen = np.clip((tileable_noise(sz, [(6, 0.6), (16, 0.4)], seed=seed + 19) - 0.64) * 3.2, 0.0, 1.0) * crack
        r = (0.14 + 0.16 * ridge + 0.05 * furrow_fine) * (0.45 + 0.55 * crack)
        g = (0.12 + 0.14 * ridge + 0.04 * furrow_fine) * (0.45 + 0.55 * crack)
        b = (0.10 + 0.11 * ridge + 0.04 * furrow_fine) * (0.45 + 0.55 * crack)
        r = r * (1.0 - 0.35 * lichen) + 0.42 * 0.35 * lichen
        g = g * (1.0 - 0.35 * lichen) + 0.46 * 0.35 * lichen
        b = b * (1.0 - 0.35 * lichen) + 0.36 * 0.35 * lichen

        alb = np.stack((r, g, b), axis=-1)
        rgh_val = np.clip(0.94 - 0.14 * ridge + 0.05 * (1.0 - crack), 0.74, 0.97)
        rgh_256 = rgh_val[::2, ::2]
        rgh_rgb = np.stack((rgh_256, rgh_256, rgh_256), axis=-1)

        alb_p = save_np_jpg(alb, f"{key}_alb", quality=82)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=78)
        rgh_p = save_np_jpg(rgh_rgb, f"{key}_rgh", quality=74)

    return _build_textured_pbr_mat(
        name,
        alb_p,
        normal_path=nrm_p,
        rough_path=rgh_p,
        base_rough=0.88,
        normal_strength=1.25,
    )


def make_rhodesian_teak_parquet_pbr(name="rhodesian_teak_parquet", seed=31):
    """
    512px authentic Harare Rhodesian Teak Herringbone Parquet Wood PBR:
    warm reddish-honey teak strips, dark varnished grain, beveled strip grooves,
    height-to-normal + specular varnished roughness ~0.24.
    """
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"teak_parquet_v2_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_q84.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_q78.jpg")
    rgh_p = os.path.join(TEX_CACHE_DIR, f"{key}_rgh_q76.jpg")

    if not (os.path.exists(alb_p) and os.path.exists(nrm_p) and os.path.exists(rgh_p)):
        sz = 512
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        # Rotate coordinates by 45 deg for true tileable herringbone (period = 4 units along rotated axes)
        # Using u_rot = (x + y)/sz * N, v_rot = (x - y)/sz * N keeps exact periodic tiling on [0, sz)!
        n_rep = 8  # integer ensures 100% seamless tiling at 45 degrees!
        ur = (xx + yy) / float(sz) * n_rep
        vr = (xx - yy) / float(sz) * n_rep

        # Herringbone block aspect ratio L:W = 4:1
        # Tile cell coordinates in integer grid
        iu = np.floor(ur).astype(np.int32)
        iv = np.floor(vr).astype(np.int32)
        fu = ur - iu  # 0..1
        fv = vr - iv  # 0..1

        # Diagonal index determines which orientation (horizontal vs vertical in rotated frame)
        # Standard herringbone pattern: plank length = 4 cells, width = 1 cell
        diag = (iu + iv) % 4
        # Determine strip ID and local (along, across) coordinates within each 4x1 teak finger
        is_u_strip = (diag < 2)
        # Wait: exact interlocking 4x1 herringbone rule:
        # In rotated (u,v), partition into 1x1 unit squares; each unit square belongs to either a
        # +U plank (4x1) or +V plank (1x4) based on ((iu + iv) mod 2) or staggered offset!
        # Let's use the exact 2x1 / 3x1 interlocking herringbone formula (guaranteed zero overlap!):
        # For L=3: shift k = (iu - iv) mod 6; if k in {0,1,2} -> U-plank starting at u0=iu-k, v0=iv;
        # else -> V-plank starting at u0=iu, v0=iv-(5-k)! Let's verify:
        # Step u->u+1 increases k by 1 -> stays in same U-plank for k=0,1,2 (length 3!).
        # Step v->v+1 decreases k by 1 -> stays in same V-plank for k=5,4,3 (length 3!).
        # Every single cell belongs to a unique 3x1 or 1x3 interlocking herringbone plank!
        L = 3
        k = (iu - iv) % (2 * L)
        is_u = k < L

        # Plank unique origin ID (for per-plank color & grain offset)
        p_u0 = np.where(is_u, iu - k, iu)
        p_v0 = np.where(is_u, iv, iv - (2 * L - 1 - k))

        # Local coordinates inside plank: along in [0..L], across in [0..1]
        along = np.where(is_u, (k + fu) / float(L), ((2 * L - 1 - k) + fv) / float(L))
        across = np.where(is_u, fv, fu)

        # Micro-bevel seam between planks
        edge_a = np.minimum(along, 1.0 - along) * L  # in unit-width scale
        edge_w = np.minimum(across, 1.0 - across)
        edge_dist = np.minimum(edge_a, edge_w)
        seam_mask = np.clip(edge_dist / 0.055, 0.0, 1.0)  # 0 at dark groove, 1 on flat face

        # Deterministic per-plank hash -> warm Rhodesian Teak tonal variety
        h1 = np.sin(p_u0 * 12.9898 + p_v0 * 78.233 + seed * 3.1) * 43758.5453
        h1 = h1 - np.floor(h1)  # 0..1
        h2 = np.sin(p_u0 * 39.346 + p_v0 * 11.135 + seed * 7.7) * 24634.6345
        h2 = h2 - np.floor(h2)  # 0..1

        # Wood grain running ALONG each plank's local axis!
        g_noise = tileable_noise(sz, [(12, 0.5), (32, 0.3), (72, 0.2)], seed=seed + 9)
        grain_phase = across * (16.0 + 10.0 * h2) + along * 2.2 + 2.4 * g_noise + h1 * 12.0
        grain_wave = 0.5 + 0.5 * np.sin(grain_phase * math.pi)
        fine_pores = 0.5 + 0.5 * np.sin((across * 46.0 + 1.5 * g_noise + h2 * 8.0) * math.pi)
        grain = 0.65 * grain_wave + 0.35 * fine_pores

        # Authentic Rhodesian Teak palette: rich warm amber-mahogany / reddish-brown / dark chocolate veins
        tone = 0.72 + 0.42 * h1  # plank-to-plank variation
        red_shift = 0.06 * (h2 - 0.5)
        r = (0.39 + red_shift) * tone * (0.76 + 0.28 * grain)
        g = (0.20 + 0.5 * red_shift) * tone * (0.72 + 0.32 * grain)
        b = 0.095 * tone * (0.70 + 0.32 * grain)

        # Darken thin varnished grooves between herringbone fingers
        groove_ao = 0.26 + 0.74 * seam_mask
        alb = np.stack((r * groove_ao, g * groove_ao, b * groove_ao), axis=-1)

        # Height map -> micro-beveled parquet finger seams + subtle wood pore relief
        height = np.clip(0.20 + 0.72 * seam_mask + 0.08 * grain * seam_mask, 0.0, 1.0)
        nrm = height_to_normal(height, strength=2.6)

        # Varnished Rhodesian Teak specular roughness: ~0.24 on polished wood, ~0.58 in seams
        rgh_val = np.clip(0.24 + 0.07 * (1.0 - grain) + 0.04 * (h2 - 0.5) + 0.34 * (1.0 - seam_mask), 0.16, 0.68)
        rgh_256 = rgh_val[::2, ::2]
        rgh_rgb = np.stack((rgh_256, rgh_256, rgh_256), axis=-1)

        alb_p = save_np_jpg(alb, f"{key}_alb", quality=84)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=78)
        rgh_p = save_np_jpg(rgh_rgb, f"{key}_rgh", quality=76)

    return _build_textured_pbr_mat(
        name,
        alb_p,
        normal_path=nrm_p,
        rough_path=rgh_p,
        base_rough=0.24,
        normal_strength=0.48,
        specular_ior=0.58,
    )


def make_ceramic_kitchen_tile_pbr(
    name="glazed_cream_kitchen_tiles",
    tiles_per_side=4,
    base_rgb=(0.86, 0.81, 0.73),
    grout_rgb=(0.56, 0.53, 0.49),
    base_rough=0.20,
    seed=41,
):
    """512px warm glazed cream ceramic kitchen floor tiles (albedo + normal + glossy roughness)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"ceramic_{name}_{tiles_per_side}_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_q82.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_q78.jpg")
    rgh_p = os.path.join(TEX_CACHE_DIR, f"{key}_rgh_q74.jpg")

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
        tile_mask = np.clip((ed - 0.020) / 0.025, 0.0, 1.0)

        # Subtle warm ceramic stone marbling & per-tile tone variation
        marble = tileable_noise(sz, [(6, 0.55), (18, 0.30), (48, 0.15)], seed=seed)
        rng = np.random.default_rng(seed)
        tvar = rng.uniform(-0.035, 0.035, size=(tiles_per_side, tiles_per_side)).astype(np.float32)
        tv = tvar[iv % tiles_per_side, iu % tiles_per_side]

        r = base_rgb[0] + tv + 0.055 * (marble - 0.5)
        g = base_rgb[1] + tv + 0.050 * (marble - 0.5)
        b = base_rgb[2] + tv + 0.045 * (marble - 0.5)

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
        rgh_256 = rgh_val[::2, ::2]
        rgh_rgb = np.stack((rgh_256, rgh_256, rgh_256), axis=-1)

        alb_p = save_np_jpg(alb, f"{key}_alb", quality=82)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=78)
        rgh_p = save_np_jpg(rgh_rgb, f"{key}_rgh", quality=74)

    return _build_textured_pbr_mat(
        name,
        alb_p,
        normal_path=nrm_p,
        rough_path=rgh_p,
        base_rough=base_rough,
        normal_strength=0.42,
        specular_ior=0.56,
    )


def make_backsplash_tile_pbr(name="kitchen_backsplash_tiles", seed=47):
    """256px running-bond glazed warm ivory/sage ceramic kitchen backsplash tiles."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"backsplash_v2_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_q82.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_q78.jpg")

    if not (os.path.exists(alb_p) and os.path.exists(nrm_p)):
        sz = 256
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        rows = 8
        cols = 4
        v = (yy / float(sz)) * rows
        iv = np.floor(v).astype(np.int32)
        u = (xx / float(sz)) * cols + 0.5 * (iv % 2)
        iu = np.floor(u).astype(np.int32)
        fu = u - iu
        fv = v - iv

        ed = np.minimum(np.minimum(fu, 1.0 - fu) * 2.0, np.minimum(fv, 1.0 - fv))
        tmask = np.clip((ed - 0.045) / 0.04, 0.0, 1.0)
        rng = np.random.default_rng(seed)
        tv = rng.uniform(-0.04, 0.04, size=(rows, cols + 2)).astype(np.float32)[iv % rows, iu % (cols + 2)]
        noise = tileable_noise(sz, [(8, 0.6), (24, 0.4)], seed=seed)

        # Warm handmade cream-sage glaze
        r = (0.86 + tv + 0.03 * (noise - 0.5)) * tmask + 0.62 * (1.0 - tmask)
        g = (0.85 + tv + 0.03 * (noise - 0.5)) * tmask + 0.60 * (1.0 - tmask)
        b = (0.78 + tv + 0.03 * (noise - 0.5)) * tmask + 0.55 * (1.0 - tmask)
        alb = np.stack((r, g, b), axis=-1)
        height = np.clip(0.2 + 0.78 * tmask + 0.02 * noise, 0.0, 1.0)
        nrm = height_to_normal(height, strength=2.8)
        alb_p = save_np_jpg(alb, f"{key}_alb", quality=82)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=78)

    return _build_textured_pbr_mat(
        name,
        alb_p,
        normal_path=nrm_p,
        base_rough=0.16,
        normal_strength=0.45,
        specular_ior=0.62,
    )


def make_zimbabwean_rug_pbr(name="moyo_zimbabwean_rug", seed=53):
    """512px patterned woven Zimbabwean geometric area rug (crimson/ochre/charcoal diamond motif)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"zimrug_v2_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_q84.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_q76.jpg")

    if not (os.path.exists(alb_p) and os.path.exists(nrm_p)):
        sz = 512
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        u = xx / float(sz)
        v = yy / float(sz)

        # Woven warp & weft threads
        warp = 0.5 + 0.5 * np.sin(xx * math.pi * 0.85)
        weft = 0.5 + 0.5 * np.sin(yy * math.pi * 0.85)
        weave = 0.55 * warp + 0.45 * weft
        fuzz = tileable_noise(sz, [(24, 0.5), (64, 0.5)], seed=seed)

        # Border distance from outer edge
        du = np.minimum(u, 1.0 - u)
        dv = np.minimum(v, 1.0 - v)
        bdist = np.minimum(du, dv)

        # Palette: rich terracotta-crimson field, warm gold-ochre, deep charcoal-espresso, cream accents
        c_field = np.array([0.48, 0.14, 0.09], dtype=np.float32)
        c_ochre = np.array([0.80, 0.56, 0.18], dtype=np.float32)
        c_dark = np.array([0.14, 0.10, 0.08], dtype=np.float32)
        c_cream = np.array([0.88, 0.81, 0.68], dtype=np.float32)

        img = np.broadcast_to(c_field, (sz, sz, 3)).copy()

        # Inner central diamond / Great Zimbabwe chevron motif
        cx = np.abs((u - 0.5) * 6.0)
        cy = np.abs((v - 0.5) * 4.5)
        diam = np.abs(((cx % 1.0) - 0.5)) + np.abs(((cy % 1.0) - 0.5))
        in_center = bdist > 0.15
        m_diam_outer = in_center & (diam > 0.36) & (diam < 0.46)
        m_diam_inner = in_center & (diam < 0.16)
        img[m_diam_outer] = c_ochre
        img[m_diam_inner] = c_cream

        # Outer border bands
        m_b1 = (bdist >= 0.025) & (bdist < 0.065)
        m_b2 = (bdist >= 0.065) & (bdist < 0.125)
        m_b3 = (bdist >= 0.125) & (bdist < 0.150)
        img[bdist < 0.025] = c_dark
        img[m_b1] = c_ochre
        img[m_b2] = c_dark
        img[m_b3] = c_cream

        # Zigzag chevron pattern inside dark border band m_b2
        zig = np.abs(((u * 18.0 + v * 18.0) % 1.0) - 0.5)
        m_zig = m_b2 & (zig < 0.18)
        img[m_zig] = c_ochre

        # Apply woven thread texture & yarn shading
        shade = 0.82 + 0.24 * weave + 0.10 * (fuzz - 0.5)
        alb = np.clip(img * shade[:, :, None], 0.0, 1.0)
        height = np.clip(0.5 + 0.35 * weave + 0.15 * fuzz, 0.0, 1.0)
        nrm = height_to_normal(height, strength=2.4)

        alb_p = save_np_jpg(alb, f"{key}_alb", quality=84)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=76)

    return _build_textured_pbr_mat(
        name,
        alb_p,
        normal_path=nrm_p,
        base_rough=0.92,
        normal_strength=0.65,
    )


def make_fabric_pbr(name, base_rgb, roughness=0.88, seed=61):
    """256px woven upholstery / linen curtain fabric PBR."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"fab_{name}_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_q80.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_q74.jpg")

    if not (os.path.exists(alb_p) and os.path.exists(nrm_p)):
        sz = 256
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        w1 = 0.5 + 0.5 * np.sin(xx * math.pi * 0.5)
        w2 = 0.5 + 0.5 * np.sin(yy * math.pi * 0.5)
        basket = 0.5 * w1 + 0.5 * w2
        n = tileable_noise(sz, [(8, 0.5), (28, 0.5)], seed=seed)
        mod = 0.86 + 0.18 * basket + 0.10 * (n - 0.5)
        alb = np.stack((base_rgb[0] * mod, base_rgb[1] * mod, base_rgb[2] * mod), axis=-1)
        nrm = height_to_normal(np.clip(0.4 + 0.45 * basket + 0.15 * n, 0.0, 1.0), strength=2.2)
        alb_p = save_np_jpg(alb, f"{key}_alb", quality=80)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=74)

    return _build_textured_pbr_mat(
        name,
        alb_p,
        normal_path=nrm_p,
        base_rough=roughness,
        normal_strength=0.45,
    )


def make_mukwa_wood_pbr(name="mukwa_wood_pbr", base_rgb=(0.24, 0.12, 0.055), roughness=0.36, seed=67):
    """256px warm dark Mukwa hardwood grain PBR for furniture, skirting, pergola & trim."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"mukwa_{name}_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_q82.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_q76.jpg")

    if not (os.path.exists(alb_p) and os.path.exists(nrm_p)):
        sz = 256
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        u = xx / float(sz)
        v = yy / float(sz)
        n = tileable_noise(sz, [(6, 0.6), (18, 0.4)], seed=seed, aniso_x=0.6, aniso_y=2.2)
        rings = 0.5 + 0.5 * np.sin((v * 14.0 + 1.8 * n) * math.tau)
        streaks = tileable_noise(sz, [(20, 0.5), (56, 0.5)], seed=seed + 3, aniso_x=0.4, aniso_y=3.0)
        g = 0.58 * rings + 0.42 * streaks
        mod = 0.72 + 0.46 * g
        alb = np.stack((base_rgb[0] * mod, base_rgb[1] * mod, base_rgb[2] * mod), axis=-1)
        nrm = height_to_normal(np.clip(0.3 + 0.6 * g, 0.0, 1.0), strength=1.8)
        alb_p = save_np_jpg(alb, f"{key}_alb", quality=82)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=76)

    return _build_textured_pbr_mat(
        name,
        alb_p,
        normal_path=nrm_p,
        base_rough=roughness,
        normal_strength=0.35,
        specular_ior=0.55,
    )


def make_granite_pbr(name="zimbabwe_nero_granite", seed=71):
    """256px speckled Zimbabwean Nero charcoal-black polished granite countertop PBR."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"granite_v2_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_q82.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_q74.jpg")

    if not (os.path.exists(alb_p) and os.path.exists(nrm_p)):
        sz = 256
        n1 = tileable_noise(sz, [(12, 0.4), (36, 0.35), (84, 0.25)], seed=seed)
        fleck = tileable_noise(sz, [(64, 0.5), (120, 0.5)], seed=seed + 5)
        quartz = np.clip((fleck - 0.68) * 3.6, 0.0, 1.0)
        base = 0.08 + 0.09 * n1
        alb = np.stack((base + 0.26 * quartz, base + 0.25 * quartz, base + 0.24 * quartz), axis=-1)
        nrm = height_to_normal(np.clip(0.5 + 0.2 * n1 + 0.1 * quartz, 0.0, 1.0), strength=0.9)
        alb_p = save_np_jpg(alb, f"{key}_alb", quality=82)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=74)

    return _build_textured_pbr_mat(
        name,
        alb_p,
        normal_path=nrm_p,
        base_rough=0.16,
        normal_strength=0.18,
        specular_ior=0.65,
    )


def make_shadecloth_pbr(name, base_rgb, seed=79):
    """256px woven HDPE dealership shade-cloth netting PBR."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = f"shade_{name}_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_q80.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_q74.jpg")
    if not (os.path.exists(alb_p) and os.path.exists(nrm_p)):
        sz = 256
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        mesh_g = (0.5 + 0.5 * np.sin(xx * math.pi * 0.6)) * (0.5 + 0.5 * np.sin(yy * math.pi * 0.6))
        n = tileable_noise(sz, [(8, 0.6), (24, 0.4)], seed=seed)
        mod = 0.72 + 0.34 * mesh_g + 0.12 * (n - 0.5)
        alb = np.stack((base_rgb[0] * mod, base_rgb[1] * mod, base_rgb[2] * mod), axis=-1)
        nrm = height_to_normal(np.clip(0.3 + 0.55 * mesh_g + 0.15 * n, 0.0, 1.0), strength=2.6)
        alb_p = save_np_jpg(alb, f"{key}_alb", quality=80)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=74)
    return _build_textured_pbr_mat(name, alb_p, normal_path=nrm_p, base_rough=0.82, normal_strength=0.55)


def make_corrugated_iron_pbr(name="harare_corrugated_ibr", base_rgb=(0.56, 0.59, 0.62), seed=83):
    """384px ribbed IBR / corrugated galvanized metal roofing & cladding PBR."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = f"ibr_{name}_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_q82.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_q78.jpg")
    rgh_p = os.path.join(TEX_CACHE_DIR, f"{key}_rgh_q74.jpg")
    if not (os.path.exists(alb_p) and os.path.exists(nrm_p) and os.path.exists(rgh_p)):
        sz = 384
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        u = xx / float(sz)
        # Trapezoidal IBR fluted profile (12 ribs across tile)
        rib = np.clip(0.5 + 0.68 * np.sin(u * 12.0 * math.tau), 0.0, 1.0)
        weather = tileable_noise(sz, [(6, 0.5), (18, 0.3), (48, 0.2)], seed=seed, aniso_x=1.4, aniso_y=0.5)
        height = np.clip(0.14 + 0.78 * rib + 0.08 * weather, 0.0, 1.0)
        nrm = height_to_normal(height, strength=6.2)
        ao = 0.74 + 0.26 * rib
        mod = ao * (0.88 + 0.24 * (weather - 0.5))
        alb = np.stack((base_rgb[0] * mod, base_rgb[1] * mod, base_rgb[2] * mod), axis=-1)
        rgh = np.clip(0.46 - 0.14 * rib + 0.16 * (1.0 - weather), 0.24, 0.72)
        rgh_s = rgh[::2, ::2]
        alb_p = save_np_jpg(alb, f"{key}_alb", quality=82)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=78)
        rgh_p = save_np_jpg(np.stack((rgh_s, rgh_s, rgh_s), axis=-1), f"{key}_rgh", quality=74)
    return _build_textured_pbr_mat(
        name, alb_p, normal_path=nrm_p, rough_path=rgh_p, base_rough=0.38, metallic=0.72, normal_strength=1.1
    )


def make_raw_concrete_column_pbr(name="avondale_raw_concrete_col", seed=89):
    """384px poured shuttered raw-concrete column PBR (matching real Avondale Shopping Centre colonnade)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = f"rawconc_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_q82.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_q76.jpg")
    if not (os.path.exists(alb_p) and os.path.exists(nrm_p)):
        sz = 384
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        v = yy / float(sz)
        n_coarse = tileable_noise(sz, [(4, 0.5), (12, 0.3), (32, 0.2)], seed=seed)
        n_fine = tileable_noise(sz, [(24, 0.5), (64, 0.5)], seed=seed + 7)
        # Subtle horizontal formwork shuttering bands & warm Harare dust gradient
        shutter = 0.96 + 0.04 * np.sin(v * 6.0 * math.tau)
        pitting = np.clip((n_fine - 0.18) / 0.12, 0.0, 1.0)
        tone = (0.64 + 0.12 * (n_coarse - 0.5) + 0.04 * (n_fine - 0.5)) * shutter * (0.82 + 0.18 * pitting)
        # Warm sun-baked Harare buff-grey concrete
        alb = np.stack((tone * 1.04, tone * 0.99, tone * 0.90), axis=-1)
        height = np.clip(0.35 + 0.45 * pitting + 0.20 * n_coarse, 0.0, 1.0)
        nrm = height_to_normal(height, strength=3.2)
        alb_p = save_np_jpg(alb, f"{key}_alb", quality=82)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=76)
    return _build_textured_pbr_mat(name, alb_p, normal_path=nrm_p, base_rough=0.78, normal_strength=0.65)


def make_louvered_aluminum_pbr(name="avondale_louver_aluminum", seed=93):
    """256px satin silver-white brushed anodized aluminum for Avondale horizontal fascia louvers."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = f"alu_louver_{seed}"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_alb_q84.jpg")
    nrm_p = os.path.join(TEX_CACHE_DIR, f"{key}_nrm_q76.jpg")
    if not (os.path.exists(alb_p) and os.path.exists(nrm_p)):
        sz = 256
        brush = tileable_noise(sz, [(12, 0.4), (36, 0.35), (84, 0.25)], seed=seed, aniso_x=0.35, aniso_y=3.5)
        dust = tileable_noise(sz, [(6, 0.6), (18, 0.4)], seed=seed + 4)
        base = 0.78 + 0.07 * (brush - 0.5) - 0.04 * dust
        alb = np.stack((base * 0.98, base * 1.00, base * 1.02), axis=-1)
        nrm = height_to_normal(np.clip(0.45 + 0.35 * brush, 0.0, 1.0), strength=1.2)
        alb_p = save_np_jpg(alb, f"{key}_alb", quality=84)
        nrm_p = save_np_jpg(nrm, f"{key}_nrm", quality=76)
    return _build_textured_pbr_mat(
        name, alb_p, normal_path=nrm_p, base_rough=0.30, metallic=0.68, normal_strength=0.25, specular_ior=0.6
    )


def make_sheer_curtain_material(name="moyo_sheer_curtain", tint=(0.96, 0.94, 0.89), alpha=0.52):
    """Soft translucent pleated sheer curtain material for classic Harare casement windows."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (tint[0], tint[1], tint[2], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.86
    bsdf.inputs["Alpha"].default_value = alpha
    if "Transmission Weight" in bsdf.inputs:
        bsdf.inputs["Transmission Weight"].default_value = 0.22
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = 0.35
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    mat.use_backface_culling = False
    return mat


def make_zimbabwe_flag_material(name="avondale_zim_flag", variant="zimbabwe"):
    """256x160 crisp Zimbabwean national flag or Avondale commercial pennant for fascia flagpoles."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = f"flag_{name}_{variant}_v2"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_q88.jpg")
    if not os.path.exists(alb_p):
        h, w = 160, 256
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        u = xx / float(w)
        v = yy / float(h)
        arr = np.zeros((h, w, 3), dtype=np.float32)
        if variant == "zimbabwe":
            # 7 horizontal stripes: Green, Gold, Red, Black, Red, Gold, Green
            stripes = [
                (0.03, 0.42, 0.16),
                (0.92, 0.72, 0.08),
                (0.76, 0.10, 0.12),
                (0.05, 0.05, 0.06),
                (0.76, 0.10, 0.12),
                (0.92, 0.72, 0.08),
                (0.03, 0.42, 0.16),
            ]
            idx = np.clip((v * 7.0).astype(np.int32), 0, 6)
            for s_i, col_c in enumerate(stripes):
                arr[idx == s_i] = col_c
            # White hoist triangle edged in black with red star + gold Zimbabwe Bird silhouette
            tri_lim = 0.34 * (1.0 - np.abs(v - 0.5) * 2.0)
            arr[u < tri_lim + 0.018] = (0.04, 0.04, 0.05)
            arr[u < tri_lim] = (0.96, 0.96, 0.95)
            d_star = np.hypot((u - 0.115) * 1.6, v - 0.50)
            arr[d_star < 0.085] = (0.80, 0.12, 0.12)
            arr[d_star < 0.045] = (0.94, 0.74, 0.12)
        elif variant == "harare_blue":
            arr[:, :] = (0.06, 0.22, 0.48)
            arr[(v > 0.38) & (v < 0.62), :] = (0.94, 0.76, 0.16)
            arr[(u > 0.14) & (u < 0.34) & (v > 0.28) & (v < 0.72), :] = (0.84, 0.14, 0.14)
        else:
            arr[:, :] = (0.05, 0.34, 0.20)
            arr[(v > 0.42) & (v < 0.58), :] = (0.96, 0.95, 0.90)
            arr[np.hypot((u - 0.32) * 1.4, v - 0.5) < 0.18] = (0.92, 0.70, 0.14)
        # Subtle fabric ripple shading
        fold = 0.90 + 0.10 * np.sin(u * 14.0 + v * 3.0)
        arr = np.clip(arr * fold[:, :, None], 0.0, 1.0)
        alb_p = save_np_jpg(arr, key, quality=88)
    mat = _build_textured_pbr_mat(name, alb_p, base_rough=0.78)
    mat.use_backface_culling = False
    return mat


def make_sunsynk_inverter_lcd_pbr(name="moyo_sunsynk_lcd"):
    """384x240 crisp backlit Sunsynk/Deye 5kVA hybrid solar inverter telemetry dashboard LCD."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = f"sunsynk_lcd_v3"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_q90.jpg")
    if not os.path.exists(alb_p):
        h, w = 240, 384
        arr = np.zeros((h, w, 3), dtype=np.float32)
        # Deep dark-navy OLED/LCD background
        arr[:, :, 0] = 0.025
        arr[:, :, 1] = 0.085
        arr[:, :, 2] = 0.145
        # Crisp cyan frame border & header bar
        arr[:5, :, :] = (0.14, 0.68, 0.88)
        arr[-5:, :, :] = (0.14, 0.68, 0.88)
        arr[:, :5, :] = (0.14, 0.68, 0.88)
        arr[:, -5:, :] = (0.14, 0.68, 0.88)
        arr[5:44, 5:w - 5, :] = (0.04, 0.18, 0.30)
        arr[44:47, 5:w - 5, :] = (0.18, 0.76, 0.94)
        # Header title
        _draw_text_rgb(arr, "SUNSYNK 5KVA HYBRID", 14, (0.94, 0.98, 1.0), scale=3)
        # Middle telemetry lines: PV + Battery + Load
        _draw_text_rgb(arr, "PV 3.4KW  BAT 98%", 64, (0.28, 0.98, 0.56), scale=3)
        _draw_text_rgb(arr, "LOAD 1.2KW  230V", 104, (0.98, 0.84, 0.28), scale=3)
        _draw_text_rgb(arr, "ZESA: BACKUP OK", 144, (0.42, 0.90, 1.0), scale=3)
        # Segmented green LiFePO4 battery SOC bar at bottom (10 cells, 9 lit green)
        bar_y0, bar_y1 = 186, 220
        arr[bar_y0 - 3:bar_y1 + 3, 28:356, :] = (0.22, 0.72, 0.86)
        arr[bar_y0:bar_y1, 31:353, :] = (0.02, 0.06, 0.10)
        for seg in range(10):
            sx0 = 36 + seg * 31
            sx1 = sx0 + 25
            col_s = (0.18, 0.95, 0.44) if seg < 9 else (0.12, 0.24, 0.20)
            arr[bar_y0 + 4:bar_y1 - 4, sx0:sx1, :] = col_s
        alb_p = save_np_jpg(arr, key, quality=90)
    return _build_textured_pbr_mat(name, alb_p, base_rough=0.14, emit_from_albedo=1.65)


def make_newspaper_material(name="moyo_harare_newspaper"):
    """256x192 crisp folded Harare newspaper print texture for coffee table."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    key = "harare_newspaper_v2"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_q86.jpg")
    if not os.path.exists(alb_p):
        h, w = 192, 256
        arr = np.ones((h, w, 3), dtype=np.float32)
        arr[:, :, 0] = 0.88
        arr[:, :, 1] = 0.85
        arr[:, :, 2] = 0.78
        # Masthead banner
        arr[12:42, 14:242, :] = (0.14, 0.16, 0.20)
        _draw_text_rgb(arr, "THE HARARE HERALD", 20, (0.96, 0.95, 0.92), scale=2)
        arr[46:49, 14:242, :] = (0.58, 0.12, 0.10)
        # Fake crisp multi-column text lines & photo box
        arr[58:124, 16:124, :] = (0.34, 0.36, 0.38)
        arr[62:120, 20:120, :] = (0.56, 0.48, 0.42)
        for ry in range(60, 176, 8):
            arr[ry:ry + 3, 134:240, :] = (0.24, 0.23, 0.22)
        for ry in range(132, 176, 8):
            arr[ry:ry + 3, 16:124, :] = (0.24, 0.23, 0.22)
        alb_p = save_np_jpg(arr, key, quality=86)
    return _build_textured_pbr_mat(name, alb_p, base_rough=0.84)


# ---------------------------------------------------------------------------
# Crisp Clock Face Dial with Roman Numerals (512px)
# ---------------------------------------------------------------------------

def _draw_segment_aa(img, x0, y0, x1, y1, thickness, color):
    """Draws an anti-aliased line segment onto HxWx3 numpy image."""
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
    """Draws crisp Roman numerals (I, V, X combinations) upright centered at (cx, cy)."""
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
    """512px antique cream enamel clock dial with crisp Roman numerals I..XII & railway minute track."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = "avondale_clock_dial_v2"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_q88.jpg")
    if not os.path.exists(alb_p):
        sz = 512
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
        cx, cy = sz * 0.5, sz * 0.5
        r_norm = np.hypot(xx - cx, yy - cy) / (sz * 0.48)

        # Warm ivory porcelain dial with subtle antique edge shading
        img = np.zeros((sz, sz, 3), dtype=np.float32)
        vig = np.clip(1.0 - 0.14 * np.power(r_norm, 2.2), 0.78, 1.0)
        img[:, :, 0] = 0.96 * vig
        img[:, :, 1] = 0.93 * vig
        img[:, :, 2] = 0.85 * vig

        ink = (0.06, 0.06, 0.07)
        brass_ink = (0.58, 0.44, 0.18)

        # Outer dark railway track circles + inner gilt decorative ring
        for rad, th, col in ((0.955, 0.014, ink), (0.875, 0.010, ink), (0.56, 0.010, brass_ink), (0.53, 0.006, ink)):
            ring_m = np.clip(1.0 - np.abs(r_norm - rad) / th, 0.0, 1.0)
            img = img * (1.0 - ring_m[:, :, None]) + np.array(col, dtype=np.float32) * ring_m[:, :, None]

        # 60 minute ticks
        for m in range(60):
            ang = (m / 60.0) * math.tau - math.pi * 0.5
            r_in = 0.878 if m % 5 != 0 else 0.848
            r_out = 0.952
            w_t = 2.0 if m % 5 != 0 else 4.2
            x0, y0 = cx + math.cos(ang) * r_in * sz * 0.48, cy + math.sin(ang) * r_in * sz * 0.48
            x1, y1 = cx + math.cos(ang) * r_out * sz * 0.48, cy + math.sin(ang) * r_out * sz * 0.48
            _draw_segment_aa(img, x0, y0, x1, y1, w_t, ink)

        # Roman numerals I..XII
        numerals = ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
        for i, num in enumerate(numerals):
            ang = (i / 12.0) * math.tau - math.pi * 0.5
            r_num = 0.72 * sz * 0.48
            nx = cx + math.cos(ang) * r_num
            ny = cy + math.sin(ang) * r_num
            h_px = 34.0 if len(num) <= 2 else (28.0 if len(num) == 3 else 24.0)
            _draw_roman_glyph(img, nx, ny, num, h_px, ink)

        alb_p = save_np_jpg(img, key, quality=88)

    return _build_textured_pbr_mat(
        name,
        alb_p,
        base_rough=0.22,
        emit_from_albedo=0.18,
    )


# ---------------------------------------------------------------------------
# Crisp Framed Harare Art Prints & Solar Inverter LCD
# ---------------------------------------------------------------------------

def make_framed_art_material(name, style="jacaranda"):
    """256px colorful Harare gallery print / family photograph with white museum mat border."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"art_{name}_{style}_v2"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_q84.jpg")
    if not os.path.exists(alb_p):
        h, w = 224, 288
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        u = xx / float(w)
        v = yy / float(h)
        # Cream museum mat background
        img = np.ones((h, w, 3), dtype=np.float32)
        img[:, :, 0] = 0.94
        img[:, :, 1] = 0.91
        img[:, :, 2] = 0.85

        in_art = (u > 0.11) & (u < 0.89) & (v > 0.13) & (v < 0.87)
        au = np.clip((u - 0.11) / 0.78, 0.0, 1.0)
        av = np.clip((v - 0.13) / 0.74, 0.0, 1.0)

        art = np.zeros((h, w, 3), dtype=np.float32)
        if style == "jacaranda":
            # Golden Harare Highveld sunset sky + violet Jacaranda avenue silhouettes
            art[:, :, 0] = 0.95 - 0.42 * (1.0 - av)
            art[:, :, 1] = 0.56 - 0.20 * (1.0 - av)
            art[:, :, 2] = 0.34 + 0.35 * (1.0 - av)
            # Distant kopje hills
            hill = 0.62 + 0.06 * np.sin(au * 6.0) + 0.04 * np.cos(au * 11.0)
            art[av > hill] = [0.22, 0.18, 0.24]
            # Road & purple blossom canopy clouds
            art[av > 0.76] = [0.36, 0.26, 0.46]
            for cx_t, cy_t, rad in ((0.24, 0.46, 0.22), (0.76, 0.44, 0.24), (0.50, 0.38, 0.17)):
                d = np.hypot((au - cx_t) * 1.1, (av - cy_t) * 1.4)
                m = d < rad
                art[m] = [0.46, 0.28, 0.72]
                m2 = d < rad * 0.65
                art[m2] = [0.64, 0.46, 0.88]
            # Dark trunks
            for tx in (0.24, 0.76):
                art[(np.abs(au - tx) < 0.025) & (av > 0.50) & (av < 0.82)] = [0.12, 0.08, 0.06]
        elif style == "great_zimbabwe":
            # Warm sepia-gold Great Zimbabwe granite walls & conical tower
            art[:, :, 0] = 0.92 - 0.22 * av
            art[:, :, 1] = 0.74 - 0.26 * av
            art[:, :, 2] = 0.44 - 0.16 * av
            # Sun disc
            sun = np.hypot(au - 0.72, av - 0.28) < 0.11
            art[sun] = [0.99, 0.92, 0.72]
            # Stone enclosure wall & iconic conical tower
            wall = (av > 0.58) & (av < 0.84)
            art[wall] = [0.34, 0.29, 0.24]
            tower = (np.abs(au - 0.44) < (0.095 - 0.03 * (0.82 - av))) & (av > 0.30) & (av < 0.84)
            art[tower] = [0.26, 0.21, 0.17]
            art[av >= 0.84] = [0.20, 0.24, 0.14]
        else:
            # Warm Kodachrome family veranda portrait silhouettes
            art[:, :, 0] = 0.78 - 0.18 * av
            art[:, :, 1] = 0.64 - 0.18 * av
            art[:, :, 2] = 0.50 - 0.15 * av
            art[av > 0.68] = [0.38, 0.24, 0.18]
            # 3 warm stylized family figures standing together
            for px, head_y, col_c in (
                (0.32, 0.38, [0.16, 0.34, 0.28]),
                (0.50, 0.34, [0.68, 0.24, 0.18]),
                (0.68, 0.44, [0.84, 0.62, 0.18]),
            ):
                head = np.hypot((au - px) * 1.2, (av - head_y) * 1.0) < 0.075
                body = (np.abs(au - px) < 0.09) & (av > head_y + 0.08) & (av < 0.84)
                art[body] = col_c
                art[head] = [0.20, 0.12, 0.08]

        # Thin inner dark bevel line around art window
        border = (
            ((np.abs(u - 0.11) < 0.008) | (np.abs(u - 0.89) < 0.008)) & (v > 0.125) & (v < 0.875)
        ) | (
            ((np.abs(v - 0.13) < 0.009) | (np.abs(v - 0.87) < 0.009)) & (u > 0.105) & (u < 0.895)
        )
        img[in_art] = art[in_art]
        img[border] = [0.22, 0.16, 0.12]
        alb_p = save_np_jpg(img, key, quality=84)

    return _build_textured_pbr_mat(name, alb_p, base_rough=0.28)


# ---------------------------------------------------------------------------
# Crisp Bitmap Signage (for small LCDs, spec boards, plaques)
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
    """Generates a compact JPEG bitmap graphic panel (ideal for LCD displays & plaques)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"sign_{name}_{width}x{height}_v2"
    alb_p = os.path.join(TEX_CACHE_DIR, f"{key}_q88.jpg")
    if not os.path.exists(alb_p):
        arr = np.zeros((height, width, 3), dtype=np.float32)
        arr[:, :, 0] = bg_rgb[0]
        arr[:, :, 1] = bg_rgb[1]
        arr[:, :, 2] = bg_rgb[2]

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
                col_c = fg_rgb if idx == 0 else accent_rgb
                _draw_text_rgb(arr, ln, yt, col_c, scale=sc)

        alb_p = save_np_jpg(arr, key, quality=88)

    return _build_textured_pbr_mat(name, alb_p, base_rough=0.28, emit_from_albedo=emit_from_albedo)


def add_sign_panel(col, name, center, width, height, mat, yaw_rad=0.0, thickness=0.06, frame_mat=None):
    """Creates a framed flat graphic panel with clean 0..1 front UVs (facing -Y when yaw=0)."""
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


# ---------------------------------------------------------------------------
# Crisp 3D Extruded DejaVuSans-Bold.ttf Architectural Lettering
# ---------------------------------------------------------------------------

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
    """Converts a DejaVuSans-Bold.ttf curve into a clean lightweight 3D mesh centered on X/Z, facing -Y."""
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

    # Remove temp curve & object immediately
    bpy.data.objects.remove(tmp_obj, do_unlink=True)
    bpy.data.curves.remove(curve, do_unlink=True)

    # Weld duplicate extruded glyph vertices & clean planar faces for compact glTF
    _bm = bmesh.new()
    _bm.from_mesh(raw_mesh)
    bmesh.ops.remove_doubles(_bm, verts=_bm.verts, dist=0.0015)
    bmesh.ops.dissolve_limit(_bm, angle_limit=math.radians(5.0), verts=_bm.verts, edges=_bm.edges)
    _bm.to_mesh(raw_mesh)
    _bm.free()

    # Measure width and auto-scale down if wider than target_max_w
    xs = [v.co.x for v in raw_mesh.vertices]
    if xs:
        cur_w = max(xs) - min(xs)
        if cur_w > target_max_w and cur_w > 1e-4:
            sc = target_max_w / cur_w
            for v in raw_mesh.vertices:
                v.co.x *= sc
                v.co.y *= sc

    # Rotate +90 deg around X so flat XY text stands upright facing -Y (front of fascia!)
    rot_m = Euler((math.pi * 0.5, 0.0, 0.0), "XYZ").to_matrix().to_4x4()
    raw_mesh.transform(rot_m)

    # Ensure UV layer exists for glTF export cleanliness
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
    """
    Creates an architectural dark framed fascia signboard with crisp 3D extruded
    `DejaVuSans-Bold.ttf` lettering mounted proud of the board face (facing -Y when yaw=0).
    """
    # 1. Framed architectural fascia backing board
    bm_b = bmesh.new()
    add_box(bm_b, (0.0, 0.0, 0.0), (width, thickness, height))
    b_obj = finalize_bmesh(bm_b, f"{name}_board", board_mat, col, uv_scale=0.5, bevel_width=0.008)
    b_obj.location = Vector(center)
    b_obj.rotation_euler = Euler((0.0, 0.0, yaw_rad), "XYZ")

    if frame_mat is not None:
        bm_f = bmesh.new()
        ft = 0.045
        fd = thickness + 0.04
        # Top, bottom, left, right perimeter trim bars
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

    # 2. Primary 3D extruded bold title lettering
    title_z = height * 0.14 if subtitle else 0.0
    title_size = height * (0.36 if subtitle else 0.44)
    m_title = _create_3d_text_mesh(f"{name}_letters", title, width * 0.88, title_size, letter_extrude, letter_mat)
    t_obj = bpy.data.objects.new(f"{name}_letters", m_title)
    t_obj.location = Vector(center) + (rot_z @ Vector((0.0, front_y, title_z)))
    t_obj.rotation_euler = Euler((0.0, 0.0, yaw_rad), "XYZ")
    link_obj(t_obj, col)

    # 3. Optional secondary 3D subtitle line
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
# High-Res Multi-Tone Botanical Leaf-Card Foliage & Organic Jacaranda Trees
# ---------------------------------------------------------------------------

def make_leaf_card_material(name, base_rgb, tip_rgb, accent_rgb=None, seed=11, size=192, style="blossom"):
    """
    Pure-NumPy alpha-cutout botanical foliage sprig card (saved as compact PNG).
    `style`: 'blossom' (dense clusters of delicate Jacaranda/Bougainvillea trumpets) or
             'bipinnate' (feathery green Jacaranda/fern leaflet fronds).
    """
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    key = f"leafcard_{name}_{style}_{size}_{seed}_v2"
    png_p = os.path.join(TEX_CACHE_DIR, f"{key}.png")
    if not os.path.exists(png_p):
        rng = np.random.default_rng(seed)
        arr = np.zeros((size, size, 4), dtype=np.float32)
        yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
        nx = (xx / float(size - 1)) * 2.0 - 1.0
        ny = (yy / float(size - 1)) * 2.0 - 1.0

        if style == "bipinnate":
            # Feathery Jacaranda bipinnate leaflet sprays radiating from central rachis twigs
            for sprig_i in range(7):
                ang0 = (sprig_i / 7.0) * math.tau + rng.uniform(-0.2, 0.2)
                for step in range(1, 9):
                    r_d = step * 0.095
                    sx = math.cos(ang0) * r_d
                    sy = math.sin(ang0) * r_d
                    for side in (-1.0, 1.0):
                        la = ang0 + side * 1.15
                        cx = sx + math.cos(la) * 0.09
                        cy = sy + math.sin(la) * 0.09
                        dx, dy = nx - cx, ny - cy
                        ca, sa = math.cos(la), math.sin(la)
                        u = (dx * ca + dy * sa) / 0.11
                        v = (-dx * sa + dy * ca) / 0.042
                        mask = (u * u + v * v) <= 1.0
                        t = float(rng.uniform(0.0, 1.0))
                        col_c = (
                            base_rgb[0] * (1.0 - t) + tip_rgb[0] * t,
                            base_rgb[1] * (1.0 - t) + tip_rgb[1] * t,
                            base_rgb[2] * (1.0 - t) + tip_rgb[2] * t,
                        )
                        arr[mask, 0] = col_c[0]
                        arr[mask, 1] = col_c[1]
                        arr[mask, 2] = col_c[2]
                        arr[mask, 3] = 1.0
        else:
            # Dense airy clusters of 52 small overlapping botanical petals/blossoms
            for _ in range(52):
                rad_c = math.sqrt(rng.uniform(0.02, 0.72))
                th_c = rng.uniform(0.0, math.tau)
                cx = math.cos(th_c) * rad_c * 0.84
                cy = math.sin(th_c) * rad_c * 0.84
                ang = rng.uniform(0.0, math.pi)
                rx = rng.uniform(0.09, 0.19)
                ry = rng.uniform(0.055, 0.12)
                dx, dy = nx - cx, ny - cy
                ca, sa = math.cos(ang), math.sin(ang)
                u = (dx * ca + dy * sa) / rx
                v = (-dx * sa + dy * ca) / ry
                mask = (u * u + v * v) <= 1.0
                t = float(rng.uniform(0.0, 1.0))
                if accent_rgb is not None and rng.uniform(0.0, 1.0) < 0.22:
                    c_src = accent_rgb
                else:
                    c_src = (
                        base_rgb[0] * (1.0 - t) + tip_rgb[0] * t,
                        base_rgb[1] * (1.0 - t) + tip_rgb[1] * t,
                        base_rgb[2] * (1.0 - t) + tip_rgb[2] * t,
                    )
                # Subtle radial petal shading (brighter center)
                shade = 0.88 + 0.18 * (1.0 - np.clip(u * u + v * v, 0.0, 1.0))
                arr[mask, 0] = np.clip(c_src[0] * shade[mask], 0.0, 1.0)
                arr[mask, 1] = np.clip(c_src[1] * shade[mask], 0.0, 1.0)
                arr[mask, 2] = np.clip(c_src[2] * shade[mask], 0.0, 1.0)
                arr[mask, 3] = 1.0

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
    bsdf.inputs["Roughness"].default_value = 0.62
    if hasattr(mat, "blend_method"):
        mat.blend_method = "CLIP"
    if hasattr(mat, "alpha_threshold"):
        mat.alpha_threshold = 0.45
    mat.use_backface_culling = False
    return mat


def add_leaf_card_cluster(bm, center, radius, card_count=18, card_size=1.05, seed=7, flatten_z=0.58):
    """Adds organically angled botanical leaf-cards with 0..1 UVs (ZERO sphere/cone blobs)."""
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
            (rng.uniform(-0.85, 0.85), rng.uniform(-0.85, 0.85), rng.uniform(0.0, math.tau)),
            "XYZ",
        ).to_matrix()
        hs = card_size * rng.uniform(0.72, 1.26) * 0.5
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
    Builds a realistic Harare Jacaranda mimosifolia:
      - Rough dark furrowed bark PBR (`jacaranda_bark_pbr`)
      - Root-flared crooked multi-segment trunk -> 5 gnarled primary limbs -> 15 secondary forks
      - Lush 3-tone multi-layer canopy (deep violet blossoms + sunlit lilac sprays + feathery green fronds)
    """
    rng = np.random.default_rng(seed)
    bark_mat = make_jacaranda_bark_pbr("jacaranda_bark_pbr", seed=23)
    mat_violet_deep = make_leaf_card_material(
        "jacaranda_violet_deep",
        base_rgb=(0.28, 0.14, 0.58),
        tip_rgb=(0.48, 0.30, 0.80),
        accent_rgb=(0.62, 0.46, 0.90),
        seed=101,
        style="blossom",
    )
    mat_lilac_bright = make_leaf_card_material(
        "jacaranda_lilac_bright",
        base_rgb=(0.52, 0.36, 0.84),
        tip_rgb=(0.76, 0.64, 0.96),
        accent_rgb=(0.84, 0.76, 0.98),
        seed=107,
        style="blossom",
    )
    mat_fern_green = make_leaf_card_material(
        "jacaranda_fern_fronds",
        base_rgb=(0.14, 0.34, 0.13),
        tip_rgb=(0.28, 0.50, 0.20),
        seed=113,
        style="bipinnate",
    )

    bx, by = base_xy
    bm_t = bmesh.new()

    # 1. Root flare + 3-segment slightly crooked main trunk
    p0 = Vector((bx, by, base_z))
    p1 = Vector((bx + rng.uniform(-0.08, 0.08), by + rng.uniform(-0.08, 0.08), base_z + height * 0.14))
    p2 = Vector((p1.x + rng.uniform(-0.14, 0.14), p1.y + rng.uniform(-0.14, 0.14), base_z + height * 0.30))
    p3 = Vector((p2.x + rng.uniform(-0.12, 0.12), p2.y + rng.uniform(-0.12, 0.12), base_z + height * 0.45))

    add_beam_between(bm_t, p0, p1, 0.36, 0.27, segments=10)
    add_beam_between(bm_t, p1, p2, 0.27, 0.22, segments=10)
    add_beam_between(bm_t, p2, p3, 0.22, 0.18, segments=10)

    # Exposed surface root buttresses
    for r_i in range(4):
        ra = (r_i / 4.0) * math.tau + rng.uniform(-0.3, 0.3)
        r_tip = Vector((bx + math.cos(ra) * 0.58, by + math.sin(ra) * 0.58, base_z + 0.04))
        r_top = Vector((bx + math.cos(ra) * 0.16, by + math.sin(ra) * 0.16, base_z + 0.55))
        add_beam_between(bm_t, r_tip, r_top, 0.07, 0.14, segments=6)

    # 2. 5 Crooked Primary Boughs -> each forks into 3 Secondary Limbs!
    canopy_tips = []
    inner_nodes = []
    for i in range(5):
        ang = (i / 5.0) * math.tau + (seed % 7) * 0.27 + rng.uniform(-0.16, 0.16)
        tilt = rng.uniform(0.48, 0.72)
        b_len = height * rng.uniform(0.24, 0.30)
        mid_pt = p3 + Vector((
            math.cos(ang) * math.sin(tilt) * b_len,
            math.sin(ang) * math.sin(tilt) * b_len,
            math.cos(tilt) * b_len,
        ))
        add_beam_between(bm_t, p3, mid_pt, 0.14, 0.095, segments=8)
        inner_nodes.append(mid_pt)

        # Fork 2-3 crooked secondary limbs from each bough elbow
        for j in range(3):
            sub_ang = ang + (j - 1) * 0.58 + rng.uniform(-0.18, 0.18)
            sub_tilt = rng.uniform(0.52, 0.92)
            s_len = height * rng.uniform(0.18, 0.27)
            tip_pt = mid_pt + Vector((
                math.cos(sub_ang) * math.sin(sub_tilt) * s_len,
                math.sin(sub_ang) * math.sin(sub_tilt) * s_len,
                math.cos(sub_tilt) * s_len,
            ))
            add_beam_between(bm_t, mid_pt, tip_pt, 0.085, 0.038, segments=6)
            canopy_tips.append(tip_pt)

    finalize_bmesh(bm_t, f"{name}_trunk", bark_mat, col, uv_scale=0.85, smooth=True)

    # 3. Multi-tone dense airy foliage canopy (deep violet + bright lilac + feathery green underlay)
    bm_deep = bmesh.new()
    bm_bright = bmesh.new()
    bm_green = bmesh.new()

    for idx, tip in enumerate(canopy_tips):
        add_leaf_card_cluster(bm_deep, tip, radius=crown_r * 0.34, card_count=9, card_size=1.08, seed=seed + idx * 11)
        add_leaf_card_cluster(
            bm_bright,
            tip + Vector((0.0, 0.0, 0.24)),
            radius=crown_r * 0.32,
            card_count=8,
            card_size=1.02,
            seed=seed + 300 + idx * 13,
        )
        if idx % 2 == 0:
            add_leaf_card_cluster(
                bm_green,
                tip + Vector((0.0, 0.0, -0.22)),
                radius=crown_r * 0.28,
                card_count=6,
                card_size=0.95,
                seed=seed + 600 + idx * 7,
            )

    for idx, node in enumerate(inner_nodes):
        add_leaf_card_cluster(
            bm_green,
            node + Vector((0.0, 0.0, 0.20)),
            radius=crown_r * 0.34,
            card_count=7,
            card_size=1.05,
            seed=seed + 800 + idx * 17,
        )

    # Crown top umbrella blossom spray
    top_c = Vector((bx, by, base_z + height * 0.90))
    add_leaf_card_cluster(bm_deep, top_c, radius=crown_r * 0.52, card_count=14, card_size=1.22, seed=seed + 911)
    add_leaf_card_cluster(bm_bright, top_c + Vector((0, 0, 0.28)), radius=crown_r * 0.50, card_count=14, card_size=1.18, seed=seed + 977)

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
# Export & Grounded Harare 1280x720 Cycles AgX Preview Renderer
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


def export_glb(out_path, max_mb=2.4):
    """Exports pure-core glTF 2.0 binary with compact embedded textures (strictly <= 2.4 MB)."""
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
        raise RuntimeError(f"GLB size {size_mb:.3f} MB exceeds {max_mb:.1f} MB limit: {out_path}")
    return size_bytes, total_tris


def add_harare_preview_site(col, plaza_half_x=16.0, plaza_half_y=11.0, mode="avondale"):
    """
    Adds grounded Harare site terrain (asphalt_harare + kerb_stone + grass_highveld + harare_earth
    + distant urban/garden context) AFTER GLB export so Cycles previews have ZERO floating-slab void!
    """
    mat_asphalt = make_repo_pbr_material("prev_asphalt", "asphalt_harare", tint=(0.82, 0.82, 0.84), normal_strength=0.65)
    mat_grass = make_repo_pbr_material("prev_grass", "grass_highveld", tint=(0.88, 0.92, 0.78), normal_strength=0.6)
    mat_earth = make_repo_pbr_material("prev_earth", "harare_earth", tint=(0.88, 0.76, 0.66), normal_strength=0.65)
    mat_kerb = make_repo_pbr_material("prev_kerb", "kerb_stone", tint=(0.90, 0.88, 0.84), normal_strength=0.55)
    mat_paint = make_pbr_solid("prev_road_paint", (0.92, 0.90, 0.84), roughness=0.65)
    mat_ctx_brick = make_repo_pbr_material("prev_ctx_brick", "facades/brick_terracotta", tint=(0.82, 0.74, 0.68), normal_strength=0.6)
    mat_ctx_stucco = make_repo_pbr_material("prev_ctx_stucco", "facades/sandstone", tint=(0.92, 0.86, 0.78), normal_strength=0.5)
    mat_ctx_roof = make_terracotta_tile_pbr("prev_ctx_roof", seed=17)

    # Large Harare red-earth & highveld grass base horizon
    bm_g = bmesh.new()
    add_box(bm_g, (0.0, 0.0, -0.06), (180.0, 180.0, 0.10))
    finalize_bmesh(bm_g, "PreviewSite_HighveldGrass", mat_grass, col, uv_scale=0.14)

    if mode == "avondale":
        # King George Rd wide tarmac street & parking apron in front of plaza (Y < -11.0)
        bm_a = bmesh.new()
        add_box(bm_a, (0.0, -24.0, -0.005), (140.0, 26.0, 0.06))
        # Side access roads East & West
        add_box(bm_a, (-30.0, 2.0, -0.008), (28.0, 42.0, 0.06))
        add_box(bm_a, (30.0, 2.0, -0.008), (28.0, 42.0, 0.06))
        finalize_bmesh(bm_a, "PreviewSite_KingGeorgeAsphalt", mat_asphalt, col, uv_scale=0.16)

        # Red Harare earth roadside verge strips & kerbs
        bm_e = bmesh.new()
        add_box(bm_e, (0.0, -39.5, -0.01), (140.0, 5.5, 0.05))
        finalize_bmesh(bm_e, "PreviewSite_HarareEarthVerge", mat_earth, col, uv_scale=0.22)

        bm_k = bmesh.new()
        add_box(bm_k, (0.0, -11.12, 0.07), (140.0, 0.34, 0.16))
        add_box(bm_k, (0.0, -36.8, 0.07), (140.0, 0.34, 0.16))
        finalize_bmesh(bm_k, "PreviewSite_RoadKerbs", mat_kerb, col, uv_scale=0.45)

        # Painted white road dashes & diagonal parking bay lines
        bm_p = bmesh.new()
        for dx in range(-45, 48, 6):
            add_box(bm_p, (float(dx), -24.5, 0.03), (2.8, 0.16, 0.01))
        for px in range(-14, 16, 3):
            add_box(bm_p, (float(px), -14.0, 0.03), (0.12, 4.4, 0.01))
        finalize_bmesh(bm_p, "PreviewSite_RoadMarkings", mat_paint, col)

        # Neighboring Avondale context buildings in distance (East & West flanks) so horizon feels alive
        bm_cb = bmesh.new()
        add_box(bm_cb, (29.0, 12.0, 3.2), (14.0, 10.0, 6.4))
        add_box(bm_cb, (-30.0, 14.0, 2.8), (15.0, 11.0, 5.6))
        finalize_bmesh(bm_cb, "PreviewSite_ContextBrick", mat_ctx_brick, col, uv_scale=0.35)

        bm_cr = bmesh.new()
        add_pitched_roof_hip_uv(bm_cr, 29.0, 12.0, 6.4, 14.0, 10.0, 2.2, overhang=0.5)
        add_pitched_roof_hip_uv(bm_cr, -30.0, 14.0, 5.6, 15.0, 11.0, 2.0, overhang=0.5)
        finalize_bmesh(bm_cr, "PreviewSite_ContextRoofs", mat_ctx_roof, col, preserve_uvs=True)

        # Distant roadside Jacarandas
        build_jacaranda_tree(col, "PreviewSite_Jac_BgE", (22.5, 1.5), height=6.5, crown_r=3.2, seed=211, base_z=0.0)
        build_jacaranda_tree(col, "PreviewSite_Jac_BgW", (-22.0, 4.0), height=6.8, crown_r=3.4, seed=223, base_z=0.0)
    else:
        # Cozy suburban Avondale garden surround outside Mai Moyo's windows
        bm_e = bmesh.new()
        add_box(bm_e, (0.0, 6.8, -0.01), (18.0, 3.5, 0.06))
        add_box(bm_e, (-8.5, 0.5, -0.01), (4.5, 12.0, 0.06))
        finalize_bmesh(bm_e, "PreviewSite_GardenBeds", mat_earth, col, uv_scale=0.25)

        # Neighboring garden wall & leafy trees visible through rear & side windows!
        bm_w = bmesh.new()
        add_box(bm_w, (0.0, 11.5, 1.25), (26.0, 0.30, 2.5))
        add_box(bm_w, (-12.5, 1.0, 1.25), (0.30, 22.0, 2.5))
        finalize_bmesh(bm_w, "PreviewSite_GardenWall", mat_ctx_stucco, col, uv_scale=0.35)

        build_jacaranda_tree(col, "PreviewSite_GardenJac_N", (-1.8, 9.2), height=5.8, crown_r=3.0, seed=307, base_z=0.0)
        build_jacaranda_tree(col, "PreviewSite_GardenJac_W", (-9.4, 1.4), height=5.5, crown_r=2.8, seed=313, base_z=0.0)


def render_cycles_agx_preview(
    out_png,
    cam_loc,
    cam_target,
    lens=32.0,
    samples=48,
    res_x=1280,
    res_y=720,
    sun_elev_deg=24.0,
    sun_azim_deg=138.0,
    exposure=-0.35,
    sky_strength=0.32,
    interior_lights=None,
):
    """Renders a 1280x720 Cycles AgX denoised preview PNG into scratch."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 8
    scene.cycles.diffuse_bounces = 4
    scene.cycles.glossy_bounces = 3
    scene.cycles.transmission_bounces = 4
    scene.cycles.transparent_max_bounces = 8

    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Punchy"
    except Exception:
        scene.view_settings.look = "None"
    scene.view_settings.exposure = exposure

    # Nishita physical sky (Harare Highveld golden late-afternoon sunlight)
    world = bpy.data.worlds.new("LOC07_PreviewWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out_w = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "NISHITA"
    sky.sun_disc = True
    sky.sun_elevation = math.radians(sun_elev_deg)
    sky.sun_rotation = math.radians(sun_azim_deg)
    sky.altitude = 1483.0  # Harare elevation in metres
    sky.air_density = 1.05
    sky.dust_density = 1.25
    bg.inputs["Strength"].default_value = sky_strength
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out_w.inputs["Surface"])

    # Warm practical interior lights (excluded from GLB since export runs before render)
    if interior_lights:
        for idx, linfo in enumerate(interior_lights):
            ldata = bpy.data.lights.new(f"preview_light_{idx}", type=linfo.get("type", "POINT"))
            ldata.energy = linfo.get("energy", 120.0)
            ldata.color = linfo.get("color", (1.0, 0.88, 0.70))
            if ldata.type == "POINT":
                ldata.shadow_soft_size = linfo.get("radius", 0.35)
            elif ldata.type == "AREA":
                ldata.shape = linfo.get("shape", "RECTANGLE")
                ldata.size = linfo.get("size", 1.8)
                if ldata.shape == "RECTANGLE":
                    ldata.size_y = linfo.get("size_y", 0.8)
            lobj = bpy.data.objects.new(f"preview_light_{idx}", ldata)
            lobj.location = Vector(linfo["loc"])
            if "rot" in linfo:
                lobj.rotation_euler = Euler(linfo["rot"], "XYZ")
            scene.collection.objects.link(lobj)

    cam_data = bpy.data.cameras.new("LOC07_PreviewCam")
    cam_data.lens = lens
    cam_data.clip_start = 0.08
    cam_data.clip_end = 350.0
    cam_obj = bpy.data.objects.new("LOC07_PreviewCam", cam_data)
    cam_obj.location = Vector(cam_loc)
    direction = Vector(cam_target) - Vector(cam_loc)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"[LOC07_PREVIEW] Rendered {res_x}x{res_y} ({samples} smp) -> {out_png}")
