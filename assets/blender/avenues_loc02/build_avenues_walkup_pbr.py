#!/usr/bin/env python3
"""
High-Detail Photorealistic 1960s Harare Avenues Walk-Up Flats Builder (PBR + GLB)
Modeled after Herbert Chitepo / Baines Ave modernist 4-story walk-up blocks (18m x 12m x 13.5m).
Uses real CC0 Poly Haven PBR texture sets cached locally and embedded into GLB.
"""

import argparse
import json
import math
import os
import subprocess
import sys
import time
import urllib.request

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

WORKSPACE = "/working_dir/c_d12f22d88898ab91"
DEFAULT_OUT = os.path.join(
    WORKSPACE, "artifacts/file_generation/ttl=63d/output/models/avenues_walkup_block.glb"
)
DEFAULT_PREVIEW = os.path.join(
    WORKSPACE, "artifacts/file_generation/ttl=63d/intermediate/preview_hq_walkup.png"
)
CACHE_DIR = os.path.join(
    WORKSPACE, "artifacts/file_generation/ttl=63d/intermediate/pbr_cache_a1"
)
USER_AGENT = (
    "Mozilla/5.0 (compatible; Google-Agent; "
    "+https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"
)

POLYHAVEN_ASSETS = [
    "beige_wall_001",
    "brick_wall_001",
    "chipped_concrete",
    "metal_plate_02",
    "corrugated_iron",
]


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Build Harare Avenues Walk-Up PBR GLB")
    parser.add_argument("--out", default=DEFAULT_OUT, help="Output .glb path")
    parser.add_argument("--preview", default=DEFAULT_PREVIEW, help="Preview .png path")
    parser.add_argument("--samples", type=int, default=48, help="Cycles samples")
    return parser.parse_args(argv)


def http_get_bytes(url: str) -> bytes:
    last_err = None
    for attempt in range(5):
        try:
            res = subprocess.run(
                [
                    "curl",
                    "-fsSL",
                    "--retry",
                    "3",
                    "--retry-delay",
                    "1",
                    "--connect-timeout",
                    "20",
                    "--max-time",
                    "60",
                    "-H",
                    f"User-Agent: {USER_AGENT}",
                    url,
                ],
                capture_output=True,
                check=True,
            )
            if res.stdout:
                return res.stdout
        except Exception as e:
            last_err = e
        try:
            req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(req, timeout=45) as resp:
                return resp.read()
        except Exception as e:
            last_err = e
        time.sleep(1.5 * (attempt + 1))
    raise RuntimeError(f"Failed to download {url}: {last_err}")


def ensure_polyhaven_pbr(asset_id: str, res: str = "1k") -> dict:
    """Download and cache Poly Haven CC0 PBR maps (Diffuse, nor_gl, Rough, AO, Metal)."""
    asset_dir = os.path.join(CACHE_DIR, asset_id)
    os.makedirs(asset_dir, exist_ok=True)
    meta_path = os.path.join(asset_dir, "files_meta.json")

    if os.path.exists(meta_path):
        with open(meta_path, "r", encoding="utf-8") as f:
            data = json.load(f)
    else:
        raw = http_get_bytes(f"https://api.polyhaven.com/files/{asset_id}")
        data = json.loads(raw.decode("utf-8"))
        with open(meta_path, "w", encoding="utf-8") as f:
            json.dump(data, f)

    paths = {}
    for map_key in ("Diffuse", "nor_gl", "Rough", "AO", "Metal"):
        if map_key not in data or not isinstance(data[map_key], dict):
            continue
        res_block = data[map_key].get(res)
        if not res_block:
            continue
        fmt = "jpg" if "jpg" in res_block else ("png" if "png" in res_block else None)
        if not fmt:
            continue
        file_url = res_block[fmt]["url"]
        local_path = os.path.join(asset_dir, f"{asset_id}_{map_key}_{res}.{fmt}")
        if not os.path.exists(local_path) or os.path.getsize(local_path) < 1024:
            blob = http_get_bytes(file_url)
            with open(local_path, "wb") as f:
                f.write(blob)
        paths[map_key] = local_path
    return paths


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_image(path: str, colorspace: str = "sRGB"):
    img = bpy.data.images.load(path, check_existing=True)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    return img


def make_pbr_material(
    name: str,
    asset_id: str,
    uv_scale=(1.0, 1.0, 1.0),
    normal_strength: float = 1.0,
    roughness_mult: float = 1.0,
    metallic_override=None,
):
    paths = ensure_polyhaven_pbr(asset_id, "1k")
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (250, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-800, 0)
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.location = (-600, 0)
    mapping.inputs["Scale"].default_value = uv_scale
    nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    if "Diffuse" in paths:
        tex_diff = nt.nodes.new("ShaderNodeTexImage")
        tex_diff.location = (-300, 260)
        tex_diff.image = load_image(paths["Diffuse"], "sRGB")
        nt.links.new(mapping.outputs["Vector"], tex_diff.inputs["Vector"])
        nt.links.new(tex_diff.outputs["Color"], bsdf.inputs["Base Color"])

    if "Rough" in paths:
        tex_rough = nt.nodes.new("ShaderNodeTexImage")
        tex_rough.location = (-300, -20)
        tex_rough.image = load_image(paths["Rough"], "Non-Color")
        nt.links.new(mapping.outputs["Vector"], tex_rough.inputs["Vector"])
        if abs(roughness_mult - 1.0) > 1e-3:
            math_r = nt.nodes.new("ShaderNodeMath")
            math_r.operation = "MULTIPLY"
            math_r.use_clamp = True
            math_r.inputs[1].default_value = roughness_mult
            math_r.location = (0, -20)
            nt.links.new(tex_rough.outputs["Color"], math_r.inputs[0])
            nt.links.new(math_r.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            nt.links.new(tex_rough.outputs["Color"], bsdf.inputs["Roughness"])

    if metallic_override is not None:
        bsdf.inputs["Metallic"].default_value = metallic_override
    elif "Metal" in paths:
        tex_metal = nt.nodes.new("ShaderNodeTexImage")
        tex_metal.location = (-300, -260)
        tex_metal.image = load_image(paths["Metal"], "Non-Color")
        nt.links.new(mapping.outputs["Vector"], tex_metal.inputs["Vector"])
        nt.links.new(tex_metal.outputs["Color"], bsdf.inputs["Metallic"])

    if "nor_gl" in paths:
        tex_nor = nt.nodes.new("ShaderNodeTexImage")
        tex_nor.location = (-300, -520)
        tex_nor.image = load_image(paths["nor_gl"], "Non-Color")
        nt.links.new(mapping.outputs["Vector"], tex_nor.inputs["Vector"])
        nor_map = nt.nodes.new("ShaderNodeNormalMap")
        nor_map.location = (0, -520)
        nor_map.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex_nor.outputs["Color"], nor_map.inputs["Color"])
        nt.links.new(nor_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_simple_pbr(
    name: str,
    color,
    metallic=0.0,
    roughness=0.4,
    alpha=1.0,
    specular=0.5,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular" in bsdf.inputs:
        bsdf.inputs["Specular"].default_value = specular
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    return mat


def box_uv_project_bmesh(bm, scale=0.5):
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


class MeshBuilder:
    def __init__(self):
        self.bms = {}
        self.mats = {}

    def get_bm(self, mat):
        if mat.name not in self.bms:
            self.bms[mat.name] = bmesh.new()
            self.mats[mat.name] = mat
        return self.bms[mat.name]

    def _merge(self, mat, tmp):
        target = self.get_bm(mat)
        me = bpy.data.meshes.new("_tmp_merge")
        tmp.to_mesh(me)
        tmp.free()
        target.from_mesh(me)
        bpy.data.meshes.remove(me)

    def box(self, mat, center, size, bevel=0.0, segments=2, rot_euler=None):
        tmp = bmesh.new()
        sx, sy, sz = size
        bmesh.ops.create_cube(tmp, size=1.0, matrix=Matrix.Diagonal((sx, sy, sz, 1.0)))
        if bevel > 0.0:
            bmesh.ops.bevel(
                tmp,
                geom=list(tmp.edges),
                offset=min(bevel, min(sx, sy, sz) * 0.3),
                segments=segments,
                affect="EDGES",
                clamp_overlap=True,
            )
        xf = Matrix.Translation(Vector(center))
        if rot_euler is not None:
            xf = xf @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        bmesh.ops.transform(tmp, matrix=xf, verts=tmp.verts)
        self._merge(mat, tmp)

    def cylinder(self, mat, center, radius, depth, segs=24, rot_euler=None, smooth=True):
        tmp = bmesh.new()
        bmesh.ops.create_cone(
            tmp,
            cap_ends=True,
            cap_tris=False,
            segments=segs,
            radius1=radius,
            radius2=radius,
            depth=depth,
        )
        if smooth:
            for f in tmp.faces:
                f.smooth = True
        xf = Matrix.Translation(Vector(center))
        if rot_euler is not None:
            xf = xf @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        bmesh.ops.transform(tmp, matrix=xf, verts=tmp.verts)
        self._merge(mat, tmp)

    def cone(self, mat, center, r1, r2, depth, segs=24, rot_euler=None, smooth=True):
        tmp = bmesh.new()
        bmesh.ops.create_cone(
            tmp,
            cap_ends=True,
            cap_tris=False,
            segments=segs,
            radius1=r1,
            radius2=r2,
            depth=depth,
        )
        if smooth:
            for f in tmp.faces:
                f.smooth = True
        xf = Matrix.Translation(Vector(center))
        if rot_euler is not None:
            xf = xf @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        bmesh.ops.transform(tmp, matrix=xf, verts=tmp.verts)
        self._merge(mat, tmp)

    def pleated_curtain(self, mat, x0, x1, y_pos, z0, z1, pleats=8, depth=0.055):
        tmp = bmesh.new()
        w = x1 - x0
        if w <= 0.05:
            tmp.free()
            return
        cols = pleats * 2 + 1
        rows = 4
        grid = []
        for r in range(rows + 1):
            t_z = r / rows
            z = z0 + (z1 - z0) * t_z
            row_verts = []
            for c in range(cols):
                t_x = c / (cols - 1)
                x = x0 + w * t_x
                wave = math.sin(t_x * pleats * 2.0 * math.pi) * depth * 0.5
                y = y_pos + wave
                row_verts.append(tmp.verts.new((x, y, z)))
            grid.append(row_verts)
        for r in range(rows):
            for c in range(cols - 1):
                f = tmp.faces.new(
                    (grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c])
                )
                f.smooth = True
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        self._merge(mat, tmp)

    def parabolic_dish(self, mat, center, radius=0.45, depth=0.14, segs=32, rings=8, rot_euler=None):
        tmp = bmesh.new()
        thick = 0.015
        for side_offset in (0.0, -thick):
            ring_verts = []
            center_v = tmp.verts.new((0.0, side_offset, 0.0))
            for ri in range(1, rings + 1):
                r_frac = ri / rings
                rad = radius * r_frac
                y_val = depth * (r_frac ** 2) + side_offset
                rv = []
                for si in range(segs):
                    ang = (2.0 * math.pi * si) / segs
                    rv.append(tmp.verts.new((rad * math.cos(ang), y_val, rad * math.sin(ang))))
                ring_verts.append(rv)
            for si in range(segs):
                sn = (si + 1) % segs
                verts = (
                    (center_v, ring_verts[0][si], ring_verts[0][sn])
                    if side_offset == 0.0
                    else (center_v, ring_verts[0][sn], ring_verts[0][si])
                )
                f = tmp.faces.new(verts)
                f.smooth = True
            for ri in range(rings - 1):
                for si in range(segs):
                    sn = (si + 1) % segs
                    if side_offset == 0.0:
                        verts = (
                            ring_verts[ri][si],
                            ring_verts[ri + 1][si],
                            ring_verts[ri + 1][sn],
                            ring_verts[ri][sn],
                        )
                    else:
                        verts = (
                            ring_verts[ri][si],
                            ring_verts[ri][sn],
                            ring_verts[ri + 1][sn],
                            ring_verts[ri + 1][si],
                        )
                    f = tmp.faces.new(verts)
                    f.smooth = True
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        xf = Matrix.Translation(Vector(center))
        if rot_euler is not None:
            xf = xf @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        bmesh.ops.transform(tmp, matrix=xf, verts=tmp.verts)
        self._merge(mat, tmp)

    def finalize_objects(self, collection, uv_scales=None):
        uv_scales = uv_scales or {}
        created = []
        total_v = 0
        total_f = 0
        for mat_name, bm in self.bms.items():
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            box_uv_project_bmesh(bm, scale=uv_scales.get(mat_name, 0.5))
            me = bpy.data.meshes.new(f"Walkup_{mat_name}")
            bm.to_mesh(me)
            bm.free()
            me.materials.append(self.mats[mat_name])
            me.use_auto_smooth = True
            me.auto_smooth_angle = math.radians(38.0)
            obj = bpy.data.objects.new(f"Walkup_{mat_name}", me)
            collection.objects.link(obj)
            created.append(obj)
            total_v += len(me.vertices)
            total_f += len(me.polygons)
        return created, total_v, total_f


def build_ribbon_window(
    mb: MeshBuilder,
    mats: dict,
    x_center: float,
    y_wall: float,
    z_sill: float,
    width: float,
    height: float,
    bays: int = 5,
    facing: str = "-Y",
    curtain_style: int = 0,
    burglar_bars: bool = False,
):
    """Build a truly recessed 1960s steel casement ribbon window with mullions, sill, lintel, glass & interior."""
    sign = -1.0 if facing == "-Y" else 1.0
    recess = 0.26
    frame_t = 0.048
    mullion_t = 0.034

    # Concrete sill & lintel
    mb.box(
        mats["concrete"],
        (x_center, y_wall + sign * 0.04, z_sill - 0.055),
        (width + 0.16, 0.38, 0.11),
        bevel=0.012,
    )
    mb.box(
        mats["concrete"],
        (x_center, y_wall + sign * 0.02, z_sill + height + 0.08),
        (width + 0.16, 0.34, 0.16),
        bevel=0.012,
    )

    # Recessed plaster reveal jambs (left & right)
    y_frame = y_wall - sign * recess
    mb.box(
        mats["plaster"],
        (x_center - width * 0.5 - 0.05, y_wall - sign * (recess * 0.5), z_sill + height * 0.5),
        (0.10, recess + 0.04, height),
    )
    mb.box(
        mats["plaster"],
        (x_center + width * 0.5 + 0.05, y_wall - sign * (recess * 0.5), z_sill + height * 0.5),
        (0.10, recess + 0.04, height),
    )

    # White steel outer perimeter frame
    mb.box(mats["steel_white"], (x_center, y_frame, z_sill + frame_t * 0.5), (width, 0.075, frame_t), bevel=0.005)
    mb.box(
        mats["steel_white"],
        (x_center, y_frame, z_sill + height - frame_t * 0.5),
        (width, 0.075, frame_t),
        bevel=0.005,
    )
    mb.box(
        mats["steel_white"],
        (x_center - width * 0.5 + frame_t * 0.5, y_frame, z_sill + height * 0.5),
        (frame_t, 0.075, height),
        bevel=0.005,
    )
    mb.box(
        mats["steel_white"],
        (x_center + width * 0.5 - frame_t * 0.5, y_frame, z_sill + height * 0.5),
        (frame_t, 0.075, height),
        bevel=0.005,
    )

    # Horizontal transom bar (top 26% fanlight)
    z_transom = z_sill + height * 0.74
    mb.box(mats["steel_white"], (x_center, y_frame, z_transom), (width - frame_t, 0.058, mullion_t), bevel=0.004)

    # Vertical mullions & casement glazing bars
    bay_w = (width - 2 * frame_t) / bays
    for i in range(1, bays):
        mx = (x_center - width * 0.5 + frame_t) + i * bay_w
        mb.box(
            mats["steel_white"],
            (mx, y_frame, z_sill + height * 0.5),
            (mullion_t, 0.058, height - frame_t),
            bevel=0.004,
        )
    z_mid = z_sill + height * 0.38
    mb.box(mats["steel_white"], (x_center, y_frame, z_mid), (width - frame_t, 0.032, 0.020), bevel=0.003)

    # Optional Harare ground-floor steel burglar bars
    if burglar_bars:
        y_bar = y_frame + sign * 0.06
        for bz_frac in (0.18, 0.38, 0.58, 0.78):
            mb.box(
                mats["dark_metal"],
                (x_center, y_bar, z_sill + height * bz_frac),
                (width - 0.06, 0.016, 0.016),
                bevel=0.002,
            )
        for i in range(1, bays * 2):
            bx = (x_center - width * 0.5) + i * (width / (bays * 2))
            mb.box(
                mats["dark_metal"],
                (bx, y_bar, z_sill + height * 0.5),
                (0.014, 0.016, height - 0.06),
                bevel=0.002,
            )

    # Reflective dark glass pane
    mb.box(
        mats["glass"],
        (x_center, y_frame - sign * 0.015, z_sill + height * 0.5),
        (width - 0.06, 0.014, height - 0.06),
    )

    # Recessed interior room box behind glass (0.72m deep)
    room_d = 0.72
    y_back = y_frame - sign * room_d
    mb.box(
        mats["interior_wall"],
        (x_center, y_back, z_sill + height * 0.5),
        (width + 0.10, 0.06, height + 0.24),
    )
    mb.box(
        mats["interior_wall"],
        (x_center, y_frame - sign * (room_d * 0.5), z_sill + height + 0.06),
        (width + 0.10, room_d, 0.05),
    )
    mb.box(
        mats["interior_wall"],
        (x_center, y_frame - sign * (room_d * 0.5), z_sill - 0.06),
        (width + 0.10, room_d, 0.05),
    )

    # 3D Pleated Curtains recessed behind glass
    y_curt = y_frame - sign * 0.15
    curt_mat = mats["curtain_cream"] if curtain_style % 2 == 0 else mats["curtain_ochre"]
    x_left = x_center - width * 0.5 + 0.06
    x_right = x_center + width * 0.5 - 0.06
    if curtain_style % 3 == 0:
        mb.pleated_curtain(curt_mat, x_left, x_left + width * 0.28, y_curt, z_sill + 0.05, z_sill + height - 0.05, pleats=5)
        mb.pleated_curtain(curt_mat, x_right - width * 0.28, x_right, y_curt, z_sill + 0.05, z_sill + height - 0.05, pleats=5)
    elif curtain_style % 3 == 1:
        mb.pleated_curtain(curt_mat, x_left, x_left + width * 0.55, y_curt, z_sill + 0.05, z_sill + height - 0.05, pleats=8)
    else:
        mb.pleated_curtain(curt_mat, x_left, x_left + width * 0.18, y_curt, z_sill + 0.05, z_sill + height - 0.05, pleats=3)
        mb.pleated_curtain(curt_mat, x_right - width * 0.42, x_right, y_curt, z_sill + 0.05, z_sill + height - 0.05, pleats=6)


def build_balcony_balustrade(mb: MeshBuilder, mats: dict, x0: float, x1: float, y_front: float, y_back: float, z_base: float):
    h = 1.04
    w = x1 - x0
    xc = 0.5 * (x0 + x1)
    mb.box(mats["dark_metal"], (xc, y_front, z_base + h), (w + 0.04, 0.048, 0.026), bevel=0.008)
    mb.box(mats["dark_metal"], (xc, y_front, z_base + h - 0.16), (w, 0.026, 0.020), bevel=0.003)
    mb.box(mats["dark_metal"], (xc, y_front, z_base + 0.10), (w, 0.028, 0.022), bevel=0.003)

    n_posts = 4
    for i in range(n_posts):
        px = x0 + (w * i) / (n_posts - 1)
        mb.box(mats["dark_metal"], (px, y_front, z_base + h * 0.5), (0.036, 0.036, h), bevel=0.004)
        mb.box(mats["dark_metal"], (px, y_front, z_base + 0.01), (0.09, 0.09, 0.02), bevel=0.003)

    picket_spacing = 0.13
    n_pickets = max(4, int(w / picket_spacing))
    for i in range(1, n_pickets):
        px = x0 + (w * i) / n_pickets
        mb.box(
            mats["dark_metal"],
            (px, y_front, z_base + 0.10 + (h - 0.26) * 0.5),
            (0.014, 0.014, h - 0.26),
            bevel=0.002,
        )

    n_rings = max(4, int(w / 0.34))
    for i in range(n_rings):
        rx = x0 + (i + 0.5) * (w / n_rings)
        mb.box(
            mats["dark_metal"],
            (rx, y_front, z_base + h - 0.08),
            (0.09, 0.016, 0.09),
            bevel=0.002,
            rot_euler=(0.0, math.radians(45.0), 0.0),
        )

    side_d = abs(y_back - y_front)
    yc = 0.5 * (y_front + y_back)
    for sx in (x0, x1):
        mb.box(mats["dark_metal"], (sx, yc, z_base + h), (0.042, side_d, 0.026), bevel=0.006)
        mb.box(mats["dark_metal"], (sx, yc, z_base + 0.10), (0.024, side_d, 0.022), bevel=0.003)
        for j in range(1, 5):
            py = y_front + (y_back - y_front) * (j / 5.0)
            mb.box(mats["dark_metal"], (sx, py, z_base + 0.10 + (h - 0.10) * 0.5), (0.014, 0.014, h - 0.10), bevel=0.002)


def build_ac_condenser(mb: MeshBuilder, mats: dict, x: float, y: float, z: float):
    w, d, h = 0.84, 0.34, 0.58
    for dx in (-0.30, 0.30):
        mb.box(mats["dark_metal"], (x + dx, y, z + 0.03), (0.10, d + 0.06, 0.06), bevel=0.006)
    mb.box(mats["corrugated"], (x, y, z + 0.06 + h * 0.5), (w, d, h), bevel=0.012)
    mb.box(mats["steel_white"], (x, y, z + 0.06 + h + 0.015), (w + 0.02, d + 0.02, 0.03), bevel=0.006)
    fx = x - 0.14
    fy = y - d * 0.5 - 0.01
    fz = z + 0.06 + h * 0.52
    mb.cylinder(mats["dark_metal"], (fx, fy, fz), 0.21, 0.02, segs=24, rot_euler=(math.radians(90.0), 0.0, 0.0))
    mb.cylinder(mats["steel_white"], (fx, fy - 0.012, fz), 0.055, 0.02, segs=16, rot_euler=(math.radians(90.0), 0.0, 0.0))
    for bar_ang in range(0, 180, 30):
        mb.box(
            mats["dark_metal"],
            (fx, fy - 0.016, fz),
            (0.41, 0.008, 0.008),
            rot_euler=(0.0, math.radians(bar_ang), 0.0),
        )
    mb.box(mats["steel_white"], (x + 0.28, y - d * 0.5 - 0.01, z + 0.34), (0.20, 0.02, 0.44), bevel=0.004)
    mb.cylinder(mats["dark_metal"], (x + w * 0.5 + 0.04, y, z + 0.20), 0.018, 0.22, segs=12, rot_euler=(0.0, math.radians(90.0), 0.0))


def build_walkup_block():
    mats = {
        "plaster": make_pbr_material("HarareCreamPlaster", "beige_wall_001", uv_scale=(1.0, 1.0, 1.0), normal_strength=0.95),
        "brick": make_pbr_material("TerracottaFaceBrick", "brick_wall_001", uv_scale=(1.2, 1.2, 1.2), normal_strength=1.15),
        "concrete": make_pbr_material("AgedConcreteSlab", "chipped_concrete", uv_scale=(0.8, 0.8, 0.8), normal_strength=1.0),
        "dark_metal": make_pbr_material(
            "WroughtIronSteel",
            "metal_plate_02",
            uv_scale=(1.5, 1.5, 1.5),
            normal_strength=0.9,
            roughness_mult=0.85,
            metallic_override=0.82,
        ),
        "corrugated": make_pbr_material(
            "WeatheredSheetMetal",
            "corrugated_iron",
            uv_scale=(1.5, 1.5, 1.5),
            normal_strength=1.0,
            metallic_override=0.72,
        ),
        "steel_white": make_simple_pbr("PaintedWhiteSteel", (0.86, 0.85, 0.81, 1.0), metallic=0.22, roughness=0.34),
        "glass": make_simple_pbr("ArchitecturalDarkGlass", (0.03, 0.07, 0.09, 1.0), metallic=0.18, roughness=0.06, alpha=0.52, specular=0.95),
        "interior_wall": make_simple_pbr("InteriorRoomPlaster", (0.36, 0.33, 0.28, 1.0), metallic=0.0, roughness=0.90),
        "curtain_cream": make_simple_pbr("CurtainCreamFabric", (0.82, 0.78, 0.68, 1.0), metallic=0.0, roughness=0.90),
        "curtain_ochre": make_simple_pbr("CurtainOchreFabric", (0.58, 0.40, 0.24, 1.0), metallic=0.0, roughness=0.90),
        "sign_board": make_simple_pbr("ShopSignFascia", (0.09, 0.24, 0.16, 1.0), metallic=0.08, roughness=0.38),
        "sign_trim": make_simple_pbr("ShopSignGoldAccent", (0.82, 0.66, 0.24, 1.0), metallic=0.45, roughness=0.32),
        "wood_door": make_simple_pbr("TeakEntryDoor", (0.26, 0.14, 0.07, 1.0), metallic=0.0, roughness=0.48),
    }

    mb = MeshBuilder()

    # Building dimensions: 18m (X: -9..9) x 12m (Y: -6..6) x 13.5m (Z: 0..13.5)
    floor_zs = [0.0, 3.25, 6.40, 9.55, 12.70]

    # 1. RECESSED STRUCTURAL INTERIOR CORE (leaves clean 3D cavities behind all front, rear & side windows!)
    # Interior core: X in [-8.2, 8.2], Y in [-3.75, 5.10], Z in [0.0, 12.70]
    mb.box(mats["plaster"], (0.0, 0.675, 6.35), (16.4, 8.85, 12.70))

    # Left & Right Projecting Wing side-return inner walls (closing the inner edges at X = ±3.8)
    for side in (-1.0, 1.0):
        mb.box(mats["plaster"], (side * 3.92, -4.85, 6.35), (0.30, 2.25, 12.70))
        # Outer side walls of wings at X = ±8.85 (built with real openings below!)
        # Top/bottom horizontal bands on front & rear wing facades will enclose the window cavities cleanly

    # 2. FRONT WING SPANDREL WALLS & JAMBS (leaving TRUE 3D recessed openings for ribbon windows!)
    for fi, fz in enumerate(floor_zs[:4]):
        fz_top = floor_zs[fi + 1]
        z_sill = fz + (1.12 if fi == 0 else 0.92)
        win_h = 1.62 if fi == 0 else 1.68
        z_lintel = z_sill + win_h
        for side_idx, side in enumerate((-1.0, 1.0)):
            wx = side * 6.40
            # Lower spandrel wall (from fz to z_sill)
            sp_bot_h = z_sill - fz
            mb.box(mats["plaster"], (wx, -5.75, fz + sp_bot_h * 0.5), (5.05, 0.42, sp_bot_h))
            # Upper spandrel wall (from z_lintel to fz_top)
            sp_top_h = fz_top - z_lintel
            mb.box(mats["plaster"], (wx, -5.75, z_lintel + sp_top_h * 0.5), (5.05, 0.42, sp_top_h))
            # Left & right vertical plaster jamb piers flanking the 4.05m ribbon window
            for jside in (-1.0, 1.0):
                jx = wx + jside * (4.05 * 0.5 + 0.28)
                mb.box(mats["plaster"], (jx, -5.75, z_sill + win_h * 0.5), (0.56, 0.42, win_h))

            # Truly recessed 5-bay ribbon casement window inside the opening!
            build_ribbon_window(
                mb,
                mats,
                x_center=wx,
                y_wall=-5.96,
                z_sill=z_sill,
                width=4.05,
                height=win_h,
                bays=5,
                facing="-Y",
                curtain_style=fi * 2 + side_idx,
                burglar_bars=(fi == 0),
            )

    # 3. CENTRAL BALCONY RECESSED FACADE WALL (Y = -4.55) WITH REAL OPENINGS (FLOORS 1-3)
    for fi, fz in enumerate(floor_zs[1:4], start=1):
        fz_top = floor_zs[fi + 1]
        # Cantilevered concrete balcony slab (Y: -4.55 to -5.85)
        mb.box(mats["concrete"], (0.0, -5.20, fz), (7.65, 1.38, 0.20), bevel=0.016)
        # Upper wall band above balcony doors & windows (z from fz+2.47 to fz_top)
        mb.box(mats["plaster"], (0.0, -4.40, fz + 2.47 + (fz_top - (fz + 2.47)) * 0.5), (7.6, 0.34, fz_top - (fz + 2.47)))

        for side_idx, (bx0, bx1) in enumerate(((-3.62, -0.26), (0.26, 3.62))):
            build_balcony_balustrade(mb, mats, bx0, bx1, y_front=-5.80, y_back=-4.58, z_base=fz + 0.10)
            bxc = 0.5 * (bx0 + bx1)
            door_x = bxc - 0.85 if side_idx == 0 else bxc + 0.85
            win_x = bxc + 0.72 if side_idx == 0 else bxc - 0.72

            # Spandrel below balcony window
            mb.box(mats["plaster"], (win_x, -4.40, fz + 0.46), (1.75, 0.34, 0.92))
            # Vertical plaster pier between door & window + outer edges
            mb.box(mats["plaster"], (bxc - 0.08 if side_idx == 0 else bxc + 0.08, -4.40, fz + 1.30), (0.42, 0.34, 2.40))
            mb.box(mats["plaster"], (bx0 if side_idx == 0 else bx1, -4.40, fz + 1.30), (0.34, 0.34, 2.40))

            # Recessed French balcony glazed door
            mb.box(mats["steel_white"], (door_x, -4.48, fz + 1.24), (1.12, 0.08, 2.28), bevel=0.006)
            mb.box(mats["glass"], (door_x, -4.46, fz + 1.40), (0.98, 0.015, 1.78))
            mb.box(mats["steel_white"], (door_x, -4.49, fz + 1.40), (0.035, 0.06, 1.78))
            mb.box(mats["steel_white"], (door_x, -4.49, fz + 0.32), (1.02, 0.05, 0.44), bevel=0.004)
            mb.box(mats["interior_wall"], (door_x, -3.85, fz + 1.24), (1.20, 0.08, 2.30))

            # Adjacent recessed balcony window
            build_ribbon_window(
                mb,
                mats,
                x_center=win_x,
                y_wall=-4.56,
                z_sill=fz + 0.92,
                width=1.55,
                height=1.55,
                bays=2,
                facing="-Y",
                curtain_style=fi + side_idx + 1,
            )

    # 4. SIDE FACADE WALLS (X = -9.0 and +9.0) WITH REAL RECESSED WINDOWS & DOWNPIPES
    for side in (-1.0, 1.0):
        sx = side * 8.85
        # Solid wall segments between the 3 window columns (py in -3.6, 0.4, 3.8; window width 1.25)
        wall_y_spans = [(-5.95, -4.22), (-2.98, -0.22), (1.02, 3.18), (4.42, 5.95)]
        for y0, y1 in wall_y_spans:
            mb.box(mats["plaster"], (sx, 0.5 * (y0 + y1), 6.35), (0.30, y1 - y0, 12.70))

        for fi, fz in enumerate(floor_zs[:4]):
            fz_top = floor_zs[fi + 1]
            z_s = fz + 1.22
            h_side = 1.20
            w_side = 1.24
            for py in (-3.6, 0.4, 3.8):
                # Spandrel below & above side window
                mb.box(mats["plaster"], (sx, py, fz + (z_s - fz) * 0.5), (0.30, w_side, z_s - fz))
                mb.box(mats["plaster"], (sx, py, z_s + h_side + (fz_top - (z_s + h_side)) * 0.5), (0.30, w_side, fz_top - (z_s + h_side)))
                # Concrete sill & lintel
                mb.box(mats["concrete"], (side * 9.02, py, z_s - 0.05), (0.34, w_side + 0.14, 0.09), bevel=0.01)
                mb.box(mats["concrete"], (side * 9.01, py, z_s + h_side + 0.06), (0.32, w_side + 0.14, 0.12), bevel=0.01)
                # Recessed white steel casement frame + dark reflective glass + interior wall
                xf = side * 8.84
                mb.box(mats["steel_white"], (xf, py, z_s + 0.025), (0.06, w_side, 0.045), bevel=0.004)
                mb.box(mats["steel_white"], (xf, py, z_s + h_side - 0.025), (0.06, w_side, 0.045), bevel=0.004)
                mb.box(mats["steel_white"], (xf, py - w_side * 0.5 + 0.025, z_s + h_side * 0.5), (0.06, 0.045, h_side), bevel=0.004)
                mb.box(mats["steel_white"], (xf, py + w_side * 0.5 - 0.025, z_s + h_side * 0.5), (0.06, 0.045, h_side), bevel=0.004)
                mb.box(mats["steel_white"], (xf, py, z_s + h_side * 0.5), (0.045, 0.032, h_side - 0.04), bevel=0.003)
                mb.box(mats["steel_white"], (xf, py, z_s + h_side * 0.68), (0.045, w_side - 0.04, 0.030), bevel=0.003)
                mb.box(mats["glass"], (xf - side * 0.015, py, z_s + h_side * 0.5), (0.014, w_side - 0.06, h_side - 0.06))
                mb.box(mats["interior_wall"], (xf - side * 0.45, py, z_s + h_side * 0.5), (0.06, w_side + 0.12, h_side + 0.16))

        # Vertical galvanized rainwater downpipe + hopper head + brackets
        dp_y = -4.6
        mb.cylinder(mats["dark_metal"], (side * 9.10, dp_y, 6.4), 0.055, 12.6, segs=16)
        mb.box(mats["dark_metal"], (side * 9.12, dp_y, 12.70), (0.22, 0.24, 0.24), bevel=0.01)
        for bz in (1.5, 4.2, 7.0, 9.8, 12.2):
            mb.box(mats["dark_metal"], (side * 9.06, dp_y, bz), (0.14, 0.14, 0.035), bevel=0.004)

    # 5. REAR FACADE WALL (Y = +5.96) WITH REAL RECESSED WINDOWS
    for x0, x1 in [(-8.8, -7.2), (-4.0, 4.0), (7.2, 8.8)]:
        mb.box(mats["plaster"], (0.5 * (x0 + x1), 5.80, 6.35), (x1 - x0, 0.34, 12.70))
    for fi, fz in enumerate(floor_zs[:4]):
        fz_top = floor_zs[fi + 1]
        z_s = fz + 1.00
        h_r = 1.55
        for side_idx, side in enumerate((-1.0, 1.0)):
            rx = side * 5.60
            mb.box(mats["plaster"], (rx, 5.80, fz + (z_s - fz) * 0.5), (3.20, 0.34, z_s - fz))
            mb.box(mats["plaster"], (rx, 5.80, z_s + h_r + (fz_top - (z_s + h_r)) * 0.5), (3.20, 0.34, fz_top - (z_s + h_r)))
            build_ribbon_window(
                mb,
                mats,
                x_center=rx,
                y_wall=5.96,
                z_sill=z_s,
                width=3.20,
                height=h_r,
                bays=4,
                facing="+Y",
                curtain_style=fi + side_idx,
                burglar_bars=(fi == 0),
            )

    # 6. TERRACOTTA FACE-BRICK GROUND PLINTH & VERTICAL FRAMING PIERS
    # Ground plinth wrapping outer sides, front wings & rear (Z: 0.0..1.05m)
    for side in (-1.0, 1.0):
        mb.box(mats["brick"], (side * 6.4, -5.96, 0.525), (5.30, 0.24, 1.05), bevel=0.014)
        mb.box(mats["brick"], (side * 9.02, 0.0, 0.525), (0.24, 12.14, 1.05), bevel=0.014)
    mb.box(mats["brick"], (0.0, 5.96, 0.525), (18.14, 0.24, 1.05), bevel=0.014)

    # Vertical terracotta face-brick framing piers
    front_pier_xs = [-8.85, -3.92, 0.0, 3.92, 8.85]
    for px in front_pier_xs:
        py = -5.96 if abs(px) > 1.0 else -5.15
        pd = 0.42 if abs(px) > 1.0 else 1.35
        pw = 0.52 if abs(px) > 1.0 else 0.44
        z_start = 0.0 if abs(px) > 1.0 else 3.25
        h_pier = 13.45 - z_start
        mb.box(mats["brick"], (px, py, z_start + h_pier * 0.5), (pw, pd, h_pier), bevel=0.016)

    for px in (-8.85, -2.05, 2.05, 8.85):
        mb.box(mats["brick"], (px, 5.96, 6.725), (0.50, 0.38, 13.45), bevel=0.015)
    for sx in (-8.98, 8.98):
        for py in (-1.8, 2.2):
            mb.box(mats["brick"], (sx, py, 6.725), (0.28, 0.50, 13.45), bevel=0.015)

    # 7. AGED CONCRETE FLOOR SLAB BANDS (STRINGCOURSES) & ROOFTOP PARAPET
    for fz in floor_zs[1:]:
        for side in (-1.0, 1.0):
            mb.box(mats["concrete"], (side * 6.4, -5.96, fz), (5.42, 0.32, 0.22), bevel=0.015)
            mb.box(mats["concrete"], (side * 9.02, 0.0, fz), (0.32, 12.24, 0.22), bevel=0.015)
        mb.box(mats["concrete"], (0.0, 5.96, fz), (18.24, 0.32, 0.22), bevel=0.015)

    parapet_h = 0.72
    parapet_z = 12.70 + parapet_h * 0.5
    for side in (-1.0, 1.0):
        mb.box(mats["plaster"], (side * 6.4, -5.85, parapet_z), (5.2, 0.28, parapet_h), bevel=0.012)
        mb.box(mats["concrete"], (side * 6.4, -5.85, 13.46), (5.38, 0.42, 0.12), bevel=0.015)
    mb.box(mats["plaster"], (0.0, -4.55, parapet_z), (7.6, 0.28, parapet_h), bevel=0.012)
    mb.box(mats["concrete"], (0.0, -4.55, 13.46), (7.76, 0.42, 0.12), bevel=0.015)
    for sx in (-8.86, 8.86):
        mb.box(mats["plaster"], (sx, 0.05, parapet_z), (0.28, 11.95, parapet_h), bevel=0.012)
        mb.box(mats["concrete"], (sx, 0.05, 13.46), (0.42, 12.18, 0.12), bevel=0.015)
    mb.box(mats["plaster"], (0.0, 5.86, parapet_z), (17.9, 0.28, parapet_h), bevel=0.012)
    mb.box(mats["concrete"], (0.0, 5.86, 13.46), (18.18, 0.42, 0.12), bevel=0.015)
    mb.box(mats["concrete"], (0.0, 0.2, 12.74), (17.6, 11.6, 0.12))

    # 8. GROUND-FLOOR COMMERCIAL SHOPFRONT BAY (X: -3.7..+3.7, Z: 0..3.25m)
    mb.box(mats["concrete"], (0.0, -5.55, 0.09), (7.6, 1.30, 0.18), bevel=0.015)
    mb.box(mats["concrete"], (0.0, -5.50, 3.14), (7.90, 1.95, 0.24), bevel=0.018)
    mb.box(mats["sign_board"], (0.0, -6.50, 3.24), (7.40, 0.10, 0.62), bevel=0.012)
    mb.box(mats["sign_trim"], (0.0, -6.56, 3.53), (7.46, 0.04, 0.045), bevel=0.005)
    mb.box(mats["sign_trim"], (0.0, -6.56, 2.95), (7.46, 0.04, 0.045), bevel=0.005)
    for lx in (-2.4, 0.0, 2.4):
        mb.cylinder(mats["dark_metal"], (lx, -6.72, 3.66), 0.016, 0.45, segs=12, rot_euler=(math.radians(90.0), 0.0, 0.0))
        mb.cone(mats["dark_metal"], (lx, -6.92, 3.58), 0.11, 0.035, 0.12, segs=16)

    mb.box(mats["brick"], (-2.15, -5.15, 0.42), (2.75, 0.28, 0.66), bevel=0.012)
    mb.box(mats["brick"], (2.15, -5.15, 0.42), (2.75, 0.28, 0.66), bevel=0.012)
    for sx in (-2.15, 2.15):
        mb.box(mats["steel_white"], (sx, -5.12, 0.78), (2.65, 0.09, 0.06), bevel=0.005)
        mb.box(mats["steel_white"], (sx, -5.12, 2.94), (2.65, 0.09, 0.06), bevel=0.005)
        mb.box(mats["steel_white"], (sx - 1.30, -5.12, 1.86), (0.06, 0.09, 2.22), bevel=0.005)
        mb.box(mats["steel_white"], (sx + 1.30, -5.12, 1.86), (0.06, 0.09, 2.22), bevel=0.005)
        mb.box(mats["steel_white"], (sx, -5.12, 2.48), (2.56, 0.07, 0.045))
        mb.box(mats["steel_white"], (sx, -5.12, 1.85), (0.04, 0.07, 2.12))
        mb.box(mats["glass"], (sx, -5.10, 1.85), (2.54, 0.018, 2.10))
        # Interior shop wall & display counter behind glass
        mb.box(mats["interior_wall"], (sx, -4.15, 1.60), (2.75, 0.08, 2.80))
        mb.box(mats["wood_door"], (sx, -4.65, 0.95), (2.10, 0.55, 0.72), bevel=0.01)
        # Exterior steel security grille
        gy = -5.22
        for gx_i in range(-5, 6):
            mb.box(mats["dark_metal"], (sx + gx_i * 0.23, gy, 1.85), (0.016, 0.018, 2.14), bevel=0.002)
        for gz in (0.88, 1.38, 1.88, 2.38, 2.84):
            mb.box(mats["dark_metal"], (sx, gy, gz), (2.56, 0.018, 0.018), bevel=0.002)
        for dx_i in range(-3, 4):
            mb.box(
                mats["dark_metal"],
                (sx + dx_i * 0.34, gy - 0.008, 1.62),
                (0.012, 0.012, 1.48),
                rot_euler=(0.0, math.radians(32.0), 0.0),
            )
            mb.box(
                mats["dark_metal"],
                (sx + dx_i * 0.34, gy - 0.008, 1.62),
                (0.012, 0.012, 1.48),
                rot_euler=(0.0, math.radians(-32.0), 0.0),
            )

    # Central double commercial entrance door (perimeter frame + 2 teak/glass door leaves)
    mb.box(mats["dark_metal"], (0.0, -5.10, 2.94), (1.58, 0.12, 0.08), bevel=0.006)
    mb.box(mats["dark_metal"], (-0.76, -5.10, 1.56), (0.08, 0.12, 2.78), bevel=0.006)
    mb.box(mats["dark_metal"], (0.76, -5.10, 1.56), (0.08, 0.12, 2.78), bevel=0.006)
    mb.box(mats["dark_metal"], (0.0, -5.10, 2.48), (1.46, 0.10, 0.06), bevel=0.005)
    for dside in (-0.36, 0.36):
        mb.box(mats["wood_door"], (dside, -5.08, 0.62), (0.68, 0.06, 0.90), bevel=0.006)
        mb.box(mats["wood_door"], (dside, -5.08, 2.34), (0.68, 0.06, 0.22), bevel=0.006)
        mb.box(mats["wood_door"], (dside - 0.28, -5.08, 1.66), (0.12, 0.06, 1.24), bevel=0.005)
        mb.box(mats["wood_door"], (dside + 0.28, -5.08, 1.66), (0.12, 0.06, 1.24), bevel=0.005)
        mb.box(mats["glass"], (dside, -5.08, 1.66), (0.46, 0.02, 1.18))
        mb.box(mats["sign_trim"], (dside - 0.20 if dside > 0 else dside + 0.20, -5.13, 1.18), (0.024, 0.04, 0.36), bevel=0.004)
    mb.box(mats["glass"], (0.0, -5.08, 2.70), (1.40, 0.02, 0.38))

    # 9. REAR BREEZE-BLOCK STAIRWELL CORE & INTERIOR STAIRS (Y = +6.0 to +7.45)
    for sx in (-1.75, 1.75):
        mb.box(mats["plaster"], (sx, 6.72, 7.55), (0.34, 1.50, 15.10), bevel=0.015)
    mb.box(mats["concrete"], (0.0, 6.72, 15.16), (3.96, 1.72, 0.22), bevel=0.018)
    mb.box(mats["concrete"], (0.0, 7.42, 0.10), (3.4, 0.70, 0.20), bevel=0.012)
    mb.box(mats["wood_door"], (0.0, 7.30, 1.20), (1.15, 0.08, 2.20), bevel=0.008)
    mb.box(mats["concrete"], (0.0, 7.36, 2.40), (3.4, 0.34, 0.20), bevel=0.012)

    block_w, block_h, block_d = 0.34, 0.34, 0.18
    cols = 8
    rows = 34
    start_x = -((cols - 1) * 0.37) * 0.5
    for r in range(rows):
        bz = 2.68 + r * 0.355
        if bz > 14.75:
            break
        for c in range(cols):
            bx = start_x + c * 0.37
            t = 0.055
            mb.box(mats["concrete"], (bx, 7.36, bz - block_h * 0.5 + t * 0.5), (block_w, block_d, t), bevel=0.004)
            mb.box(mats["concrete"], (bx, 7.36, bz + block_h * 0.5 - t * 0.5), (block_w, block_d, t), bevel=0.004)
            mb.box(mats["concrete"], (bx - block_w * 0.5 + t * 0.5, 7.36, bz), (t, block_d, block_h - 2 * t), bevel=0.004)
            mb.box(mats["concrete"], (bx + block_w * 0.5 - t * 0.5, 7.36, bz), (t, block_d, block_h - 2 * t), bevel=0.004)

    for fi in range(4):
        z0 = floor_zs[fi]
        z_half = z0 + 1.58
        mb.box(mats["concrete"], (0.0, 6.72, z_half), (3.15, 1.15, 0.16), bevel=0.01)
        for s in range(8):
            sz = z0 + (s + 0.5) * (1.58 / 8.0)
            sx = -1.25 + s * 0.28
            mb.box(mats["concrete"], (sx, 6.38, sz), (0.30, 0.95, 0.18), bevel=0.006)
        mb.box(
            mats["dark_metal"],
            (-0.2, 6.82, z0 + 1.45),
            (2.4, 0.03, 0.03),
            rot_euler=(0.0, math.radians(-32.0), 0.0),
        )

    # 10. ROOFTOP DETAILS: SATELLITE DISH, AC CONDENSER UNITS, VENT PIPES & PENTHOUSE DOOR
    roof_z = 12.80
    mb.box(mats["dark_metal"], (0.0, 5.98, roof_z + 1.05), (1.05, 0.10, 2.08), bevel=0.008)

    dish_x, dish_y, dish_z = -6.8, -3.6, roof_z
    mb.box(mats["concrete"], (dish_x, dish_y, dish_z + 0.06), (0.65, 0.65, 0.12), bevel=0.01)
    mb.cylinder(mats["dark_metal"], (dish_x, dish_y, dish_z + 0.65), 0.032, 1.15, segs=16)
    mb.parabolic_dish(
        mats["steel_white"],
        (dish_x, dish_y - 0.08, dish_z + 1.25),
        radius=0.52,
        depth=0.16,
        segs=32,
        rings=8,
        rot_euler=(math.radians(-32.0), 0.0, math.radians(24.0)),
    )
    mb.cylinder(
        mats["dark_metal"],
        (dish_x - 0.12, dish_y - 0.36, dish_z + 1.38),
        0.012,
        0.58,
        segs=10,
        rot_euler=(math.radians(65.0), 0.0, math.radians(24.0)),
    )
    mb.cylinder(
        mats["dark_metal"],
        (dish_x - 0.22, dish_y - 0.56, dish_z + 1.48),
        0.035,
        0.10,
        segs=14,
        rot_euler=(math.radians(65.0), 0.0, math.radians(24.0)),
    )

    for ax, ay in [(-4.8, -1.8), (-3.6, -1.8), (4.8, -1.8), (6.0, -1.8)]:
        build_ac_condenser(mb, mats, ax, ay, roof_z)

    for vx, vy in [(-7.5, 3.8), (-2.6, 4.2), (2.6, 4.2), (7.5, 3.8)]:
        mb.cylinder(mats["dark_metal"], (vx, vy, roof_z + 0.45), 0.055, 0.90, segs=16)
        mb.cone(mats["dark_metal"], (vx, vy, roof_z + 0.94), 0.11, 0.02, 0.09, segs=16)

    uv_scales = {
        "HarareCreamPlaster": 0.35,
        "TerracottaFaceBrick": 0.48,
        "AgedConcreteSlab": 0.40,
        "WroughtIronSteel": 0.85,
        "WeatheredSheetMetal": 0.70,
    }
    objs, total_v, total_f = mb.finalize_objects(bpy.context.scene.collection, uv_scales=uv_scales)
    return objs, total_v, total_f


def export_glb(out_path: str):
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.file.pack_all()
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_apply=True,
    )


def render_preview(preview_path: str, samples: int = 48):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = -0.6

    # Properly exposed Nishita Physical Sky Sunlight (Harare golden afternoon)
    world = bpy.data.worlds.new("HarareSky")
    scene.world = world
    world.use_nodes = True
    wnt = world.node_tree
    wnt.nodes.clear()
    w_out = wnt.nodes.new("ShaderNodeOutputWorld")
    bg = wnt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 0.14
    sky = wnt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "NISHITA"
    sky.sun_disc = True
    sky.sun_elevation = math.radians(30.0)
    sky.sun_rotation = math.radians(-130.0)
    sky.altitude = 1480.0
    sky.air_density = 1.0
    sky.dust_density = 1.15
    wnt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    wnt.links.new(bg.outputs["Background"], w_out.inputs["Surface"])

    # Ground plane for architectural preview shadow ONLY (added after GLB export)
    bpy.ops.mesh.primitive_plane_add(size=120.0, location=(0.0, 0.0, -0.005))
    ground = bpy.context.active_object
    gmat = make_simple_pbr("PreviewAsphalt", (0.14, 0.14, 0.135, 1.0), metallic=0.0, roughness=0.90)
    ground.data.materials.append(gmat)

    # Clean 3/4 architectural camera framing
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 36.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_pos = Vector((20.5, -24.5, 9.8))
    target = Vector((0.0, 0.0, 6.7))
    cam_obj.location = cam_pos
    cam_obj.rotation_euler = (target - cam_pos).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    os.makedirs(os.path.dirname(preview_path), exist_ok=True)
    scene.render.filepath = preview_path
    try:
        bpy.ops.render.render(write_still=True)
    except RuntimeError as exc:
        if "OpenImageDenoiser" in str(exc) or "denoise" in str(exc).lower():
            scene.cycles.use_denoising = False
            bpy.ops.render.render(write_still=True)
        else:
            raise


def main():
    args = parse_args()
    clear_scene()
    _, total_v, total_f = build_walkup_block()
    export_glb(args.out)
    render_preview(args.preview, samples=args.samples)
    print(f"WALKUP_STATS vertices={total_v} faces={total_f}")
    print(f"WALKUP_TEXTURES {','.join(POLYHAVEN_ASSETS)}")
    print(f"WALKUP_OUT {args.out}")
    print(f"WALKUP_PREVIEW {args.preview}")


if __name__ == "__main__":
    main()
