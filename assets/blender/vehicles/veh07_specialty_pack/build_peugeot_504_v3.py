import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix

BASE_GLB = "/tmp/veh_v3/openx/extracted/vehicles/generic_sedan_1990/generic_sedan_1990.glb"
TEX_DIR = "/tmp/veh_v3/peugeot_504"
OUT_DIR = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3"
OUT_GLB = os.path.join(OUT_DIR, "veh07_peugeot_504.glb")

os.makedirs(OUT_DIR, exist_ok=True)

# 1. Fresh scene & import base GLB
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=BASE_GLB)

veh_root = bpy.data.objects.new("VEH07_Peugeot_504_Saloon", None)
bpy.context.scene.collection.objects.link(veh_root)

# Remove old Euro plates & old front headlamp bulbs (KEEP corner front indicators so corners have zero gap!)
to_delete = [
    "License_Plate_0", "License_Plate_1",
    "Light_High_Beam_Left_0", "Light_High_Beam_Right_0",
    "Light_Low_Beam_Left_0", "Light_Low_Beam_Right_0",
]
for name in to_delete:
    obj = bpy.data.objects.get(name)
    if obj:
        bpy.data.objects.remove(obj, do_unlink=True)

# Trim ONLY the inner front headlamp lenses (X > 0.5 and |Y| < 0.73 in original scale) from Lamp_Housings
# so the contoured wrap-around amber corner turn signals stay intact and flush!
lh = bpy.data.objects.get("Lamp_Housings")
if lh and lh.type == 'MESH':
    bm = bmesh.new()
    bm.from_mesh(lh.data)
    mw = lh.matrix_world
    del_faces = [
        f for f in bm.faces
        if (mw @ f.calc_center_median()).x > 0.5 and abs((mw @ f.calc_center_median()).y) < 0.74
    ]
    if del_faces:
        bmesh.ops.delete(bm, geom=del_faces, context='FACES')
    bm.to_mesh(lh.data)
    bm.free()

# Unparent meshes while preserving world transforms & clean up empty nodes
all_meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
for o in all_meshes:
    mw = o.matrix_world.copy()
    o.parent = None
    o.matrix_world = mw
for o in list(bpy.context.scene.objects):
    if o.type == 'EMPTY' and o != veh_root:
        bpy.data.objects.remove(o, do_unlink=True)

# Scale vehicle to exact 1978 Peugeot 504 Saloon dimensions: 4.49m L x 1.69m W x 1.46m H
SX = 4.49 / 5.166       # 0.86914
SY = 1.69 / 1.867       # 0.90520
WHEEL_XZ_SCALE = 0.908  # keeps wheels circular (0.585m diameter)
WHEEL_Y_SCALE = 0.80    # classic 175SR14 tire width
BODY_Z_DROP = -0.022
SZ = (1.46 - BODY_Z_DROP) / 1.426

wheel_names = {"Wheel_0_0", "Wheel_0_1", "Wheel_1_0", "Wheel_1_1"}
wheel_centers = {}

for o in all_meshes:
    if o.name in wheel_names:
        bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
        cx = 0.5 * (min(v.x for v in bb) + max(v.x for v in bb))
        cy = 0.5 * (min(v.y for v in bb) + max(v.y for v in bb))
        cz = 0.5 * (min(v.z for v in bb) + max(v.z for v in bb))
        new_cx = cx * SX
        new_cy = cy * SY
        bm = bmesh.new()
        bm.from_mesh(o.data)
        mw = o.matrix_world
        for v in bm.verts:
            wv = mw @ v.co
            dx = (wv.x - cx) * WHEEL_XZ_SCALE
            dy = (wv.y - cy) * WHEEL_Y_SCALE
            dz = (wv.z - cz) * WHEEL_XZ_SCALE
            v.co = Vector((new_cx + dx, new_cy + dy, cz * WHEEL_XZ_SCALE + dz))
        min_wz = min(v.co.z for v in bm.verts)
        for v in bm.verts:
            v.co.z -= min_wz
        min_x = min(v.co.x for v in bm.verts)
        max_x = max(v.co.x for v in bm.verts)
        min_y = min(v.co.y for v in bm.verts)
        max_y = max(v.co.y for v in bm.verts)
        max_z = max(v.co.z for v in bm.verts)
        wheel_centers[o.name] = {
            "cx": 0.5 * (min_x + max_x),
            "cy": 0.5 * (min_y + max_y),
            "outer_y": max_y if new_cy > 0 else min_y,
            "cz": 0.5 * max_z,
            "radius": 0.5 * max_z,
            "side": 1.0 if new_cy > 0 else -1.0,
        }
        bm.to_mesh(o.data)
        bm.free()
        o.matrix_world = Matrix.Identity(4)
        o.data.update()
    else:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        mw = o.matrix_world
        for v in bm.verts:
            wv = mw @ v.co
            v.co = Vector((wv.x * SX, wv.y * SY, wv.z * SZ + BODY_Z_DROP))
        bm.to_mesh(o.data)
        bm.free()
        o.matrix_world = Matrix.Identity(4)
        o.data.update()

for o in all_meshes:
    o.data.use_auto_smooth = True
    o.data.auto_smooth_angle = math.radians(38)
    for p in o.data.polygons:
        p.use_smooth = True

# ---------------------------------------------------------------------------
# 2. PHOTOREALISTIC AUTOMOTIVE PBR MATERIALS (Principled BSDF)
# ---------------------------------------------------------------------------
def make_pbr_mat(name, base_color, metallic=0.0, roughness=0.5, clearcoat=0.0,
                 clearcoat_roughness=0.03, ior=1.45, transmission=0.0, specular=0.5,
                 alpha=1.0, bump_scale=0.0, bump_strength=0.0):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular"].default_value = specular
    bsdf.inputs["Clearcoat"].default_value = clearcoat
    bsdf.inputs["Clearcoat Roughness"].default_value = clearcoat_roughness
    bsdf.inputs["IOR"].default_value = ior
    bsdf.inputs["Transmission"].default_value = transmission
    bsdf.inputs["Alpha"].default_value = alpha

    if bump_scale > 0.0 and bump_strength > 0.0:
        tex_coord = nt.nodes.new("ShaderNodeTexCoord")
        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = bump_scale
        noise.inputs["Detail"].default_value = 4.0
        bump = nt.nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.002
        nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
        nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat

# Classic 1978 Peugeot 504 Warm Vintage Champagne / Sahara Beige Metallic Lacquer
mat_body = make_pbr_mat(
    "Body",
    base_color=(0.48, 0.38, 0.24),  # Rich warm vintage champagne metallic beige (linear RGB)
    metallic=0.38,
    roughness=0.13,
    clearcoat=1.0,
    clearcoat_roughness=0.02,
    specular=0.68,
)

# Dark tinted reflective cabin glass
mat_glass = bpy.data.materials.get("Body_Glass") or bpy.data.materials.new("Body_Glass")
mat_glass.use_nodes = True
nt = mat_glass.node_tree
nt.nodes.clear()
out_g = nt.nodes.new("ShaderNodeOutputMaterial")
bsdf_g = nt.nodes.new("ShaderNodeBsdfPrincipled")
bsdf_g.inputs["Base Color"].default_value = (0.012, 0.020, 0.018, 1.0)
bsdf_g.inputs["Metallic"].default_value = 0.08
bsdf_g.inputs["Roughness"].default_value = 0.015
bsdf_g.inputs["IOR"].default_value = 1.52
bsdf_g.inputs["Specular"].default_value = 0.90
bsdf_g.inputs["Clearcoat"].default_value = 1.0
bsdf_g.inputs["Clearcoat Roughness"].default_value = 0.01
bsdf_g.inputs["Alpha"].default_value = 0.85
nt.links.new(bsdf_g.outputs["BSDF"], out_g.inputs["Surface"])
mat_glass.blend_method = 'BLEND'

mat_chrome = make_pbr_mat("Chrome", base_color=(0.95, 0.95, 0.96), metallic=1.0, roughness=0.035, specular=0.9)
mat_chrome_satin = make_pbr_mat("Chrome_Satin", base_color=(0.86, 0.86, 0.88), metallic=0.98, roughness=0.12)
mat_gold = make_pbr_mat("Peugeot_Gold", base_color=(0.88, 0.66, 0.22), metallic=1.0, roughness=0.12, clearcoat=0.4)
mat_steel_wheel = make_pbr_mat("Steel_Wheel", base_color=(0.54, 0.55, 0.57), metallic=0.72, roughness=0.28, clearcoat=0.3)
mat_steel = make_pbr_mat("Steel", base_color=(0.45, 0.46, 0.48), metallic=0.9, roughness=0.35)
mat_tire = make_pbr_mat("Tire", base_color=(0.022, 0.022, 0.024), metallic=0.0, roughness=0.82, specular=0.20, bump_scale=280.0, bump_strength=0.10)
mat_rubber = make_pbr_mat("Black_Rubber_Trim", base_color=(0.018, 0.018, 0.020), metallic=0.0, roughness=0.62, specular=0.22, bump_scale=150.0, bump_strength=0.04)

make_pbr_mat("Black_Plastic", base_color=(0.024, 0.024, 0.026), metallic=0.0, roughness=0.48, specular=0.35)
make_pbr_mat("Black_Matte", base_color=(0.018, 0.018, 0.020), metallic=0.0, roughness=0.78, specular=0.18)
make_pbr_mat("Grey_Plastic", base_color=(0.12, 0.11, 0.10), metallic=0.0, roughness=0.65, specular=0.25)
make_pbr_mat("Mirror_Glass", base_color=(0.94, 0.96, 0.97), metallic=1.0, roughness=0.01)

mat_lens_red = make_pbr_mat("Lens_Red", base_color=(0.68, 0.012, 0.008), metallic=0.0, roughness=0.06, clearcoat=1.0, clearcoat_roughness=0.02, ior=1.50, transmission=0.72, specular=0.8)
mat_lens_amber = make_pbr_mat("Lens_Amber", base_color=(0.92, 0.30, 0.008), metallic=0.0, roughness=0.06, clearcoat=1.0, clearcoat_roughness=0.02, ior=1.50, transmission=0.72, specular=0.8)
mat_lens_clear = make_pbr_mat("Lens_Clear", base_color=(0.92, 0.94, 0.95), metallic=0.0, roughness=0.05, clearcoat=1.0, ior=1.52, transmission=0.88, specular=0.85)
make_pbr_mat("Lamp_Red", base_color=(0.55, 0.01, 0.01), metallic=0.35, roughness=0.18, clearcoat=0.8)
make_pbr_mat("Lamp_Amber", base_color=(0.85, 0.28, 0.01), metallic=0.35, roughness=0.18, clearcoat=0.8)
make_pbr_mat("Lamp_White", base_color=(0.85, 0.85, 0.82), metallic=0.6, roughness=0.15)

# Fluted Pininfarina headlamp glass lens material
mat_headlamp_glass = bpy.data.materials.new("Peugeot_Headlamp_Glass")
mat_headlamp_glass.use_nodes = True
nt = mat_headlamp_glass.node_tree
nt.nodes.clear()
out_hl = nt.nodes.new("ShaderNodeOutputMaterial")
bsdf_hl = nt.nodes.new("ShaderNodeBsdfPrincipled")
bsdf_hl.inputs["Base Color"].default_value = (0.94, 0.96, 0.98, 1.0)
bsdf_hl.inputs["Roughness"].default_value = 0.04
bsdf_hl.inputs["IOR"].default_value = 1.52
bsdf_hl.inputs["Transmission"].default_value = 0.90
bsdf_hl.inputs["Clearcoat"].default_value = 1.0
bsdf_hl.inputs["Clearcoat Roughness"].default_value = 0.02
bsdf_hl.inputs["Specular"].default_value = 0.9
tex_hl = nt.nodes.new("ShaderNodeTexImage")
img_hl = bpy.data.images.load(os.path.join(TEX_DIR, "headlamp_fluted_bump.png"))
img_hl.colorspace_settings.name = 'Non-Color'
tex_hl.image = img_hl
bump_hl = nt.nodes.new("ShaderNodeBump")
bump_hl.inputs["Strength"].default_value = 0.35
bump_hl.inputs["Distance"].default_value = 0.004
nt.links.new(tex_hl.outputs["Color"], bump_hl.inputs["Height"])
nt.links.new(bump_hl.outputs["Normal"], bsdf_hl.inputs["Normal"])
nt.links.new(bsdf_hl.outputs["BSDF"], out_hl.inputs["Surface"])

# Upgrade side mirrors to classic polished chrome
for mname in ("Mirror_Side_Left_0", "Mirror_Side_Right_0"):
    mobj = bpy.data.objects.get(mname)
    if mobj:
        for i, m in enumerate(mobj.data.materials):
            if m and m.name == "Black_Plastic":
                mobj.data.materials[i] = mat_chrome

def make_image_mat(name, img_path, metallic=0.1, roughness=0.25, clearcoat=0.5):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(img_path)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Clearcoat"].default_value = clearcoat
    bsdf.inputs["Clearcoat Roughness"].default_value = 0.08
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat

mat_plate_front = make_image_mat("Zim_Plate_Front", os.path.join(TEX_DIR, "plate_front_aaz5048.png"), metallic=0.15, roughness=0.24, clearcoat=0.5)
mat_plate_rear = make_image_mat("Zim_Plate_Rear", os.path.join(TEX_DIR, "plate_rear_aaz5048.png"), metallic=0.15, roughness=0.24, clearcoat=0.5)
mat_lion_badge = make_image_mat("Peugeot_Lion_Emblem", os.path.join(TEX_DIR, "peugeot_lion_badge.png"), metallic=0.85, roughness=0.18, clearcoat=0.5)

# ---------------------------------------------------------------------------
# 3. CUSTOM BODY-HUGGING 1978 PEUGEOT 504 HARDWARE & TRIM
# ---------------------------------------------------------------------------
def add_box(name, center, size, mat, bevel=0.005, rot=(0, 0, 0)):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect='EDGES', clamp_overlap=True)
    bm.to_mesh(mesh)
    bm.free()
    obj.location = center
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    obj.data.use_auto_smooth = True
    obj.data.auto_smooth_angle = math.radians(35)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj

def add_textured_quad_box(name, center, thickness_x, width_y, height_z, face_dir, mat_front, mat_back, rot=(0, 0, 0)):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat_back)
    obj.data.materials.append(mat_front)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    hx, hy, hz = thickness_x * 0.5, width_y * 0.5, height_z * 0.5
    v0 = bm.verts.new((-hx, -hy, -hz))
    v1 = bm.verts.new((-hx,  hy, -hz))
    v2 = bm.verts.new((-hx,  hy,  hz))
    v3 = bm.verts.new((-hx, -hy,  hz))
    v4 = bm.verts.new(( hx, -hy, -hz))
    v5 = bm.verts.new(( hx,  hy, -hz))
    v6 = bm.verts.new(( hx,  hy,  hz))
    v7 = bm.verts.new(( hx, -hy,  hz))
    f_pos_x = bm.faces.new((v4, v5, v6, v7))
    f_neg_x = bm.faces.new((v1, v0, v3, v2))
    bm.faces.new((v0, v4, v7, v3))
    bm.faces.new((v5, v1, v2, v6))
    bm.faces.new((v3, v7, v6, v2))
    bm.faces.new((v1, v5, v4, v0))
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    target_f = f_pos_x if face_dir > 0 else f_neg_x
    target_f.material_index = 1
    for loop, uv in zip(target_f.loops, uvs):
        loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()
    obj.location = center
    obj.rotation_euler = rot
    return obj

def build_contoured_bumper(name, pts_xy, z_center, height, thickness, mat_main, mat_strip, is_front=True):
    """Sweeps a smooth beveled chrome steel bumper blade & inset rubber rub-strip along exact (X, Y) body contour."""
    # Build full left-to-right polyline (mirror positive Y pts to negative Y)
    full_pts = []
    for x, y in reversed(pts_xy[1:]):
        full_pts.append(Vector((x, -y, z_center)))
    for x, y in pts_xy:
        full_pts.append(Vector((x, y, z_center)))

    def sweep_strip(sname, prof_pts, mat, bevel_amt=0.008):
        mesh = bpy.data.meshes.new(sname)
        obj = bpy.data.objects.new(sname, mesh)
        bpy.context.scene.collection.objects.link(obj)
        bm = bmesh.new()
        rings = []
        n_pts = len(full_pts)
        for i, p in enumerate(full_pts):
            if i == 0:
                t = (full_pts[1] - full_pts[0]).normalized()
            elif i == n_pts - 1:
                t = (full_pts[-1] - full_pts[-2]).normalized()
            else:
                t = (full_pts[i + 1] - full_pts[i - 1]).normalized()
            # Outward normal in XY plane
            up = Vector((0, 0, 1))
            out_n = t.cross(up).normalized()
            # Ensure outward points +X at center for front, -X at center for rear
            if is_front and out_n.x < 0 and abs(p.y) < 0.5:
                out_n = -out_n
            if (not is_front) and out_n.x > 0 and abs(p.y) < 0.5:
                out_n = -out_n
            # Consistent orientation across whole curve
            if not is_front:
                out_n = -t.cross(up).normalized()
            else:
                out_n = t.cross(up).normalized()
            # Check center sign: at y=0, full_pts goes -Y -> +Y so t = (0, 1, 0), t x up = (1, 0, 0) = +X!
            # So for front: out_n = t x up (+X at center, +Y at left, -Y at right).
            # For rear: full_pts also goes -Y -> +Y, so t = (0, 1, 0), -t x up = (-1, 0, 0) = -X at center!
            ring = [bm.verts.new(p + out_n * u + up * v) for (u, v) in prof_pts]
            rings.append(ring)
        n_prof = len(prof_pts)
        for i in range(n_pts - 1):
            r0, r1 = rings[i], rings[i + 1]
            for j in range(n_prof):
                jn = (j + 1) % n_prof
                bm.faces.new((r0[j], r1[j], r1[jn], r0[jn]))
        # Cap ends
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        if bevel_amt > 0:
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel_amt, segments=2, affect='EDGES', clamp_overlap=True)
        bm.to_mesh(mesh)
        bm.free()
        obj.data.materials.append(mat)
        obj.data.use_auto_smooth = True
        obj.data.auto_smooth_angle = math.radians(40)
        for p in obj.data.polygons:
            p.use_smooth = True
        return obj

    hh = height * 0.5
    # Sculpted C-channel bumper cross-section: extends inward (-thickness) into body so zero gap, outward (+0.025)
    chrome_prof = [
        (-thickness, -hh),
        (0.015, -hh),
        (0.028, -hh * 0.55),
        (0.028,  hh * 0.55),
        (0.015,  hh),
        (-thickness,  hh),
    ]
    sweep_strip(f"{name}_ChromeBlade", chrome_prof, mat_main, bevel_amt=0.006)

    # Inset black rubber rub strip proud by 8mm on the face
    rh = height * 0.22
    rub_prof = [
        (0.015, -rh),
        (0.036, -rh),
        (0.036,  rh),
        (0.015,  rh),
    ]
    sweep_strip(f"{name}_RubberStrip", rub_prof, mat_strip, bevel_amt=0.003)

# --- A. CONTOURED WRAP-AROUND CHROME FRONT & REAR BUMPERS + BLACK RUBBER OVERRIDERS ---
# Exact sampled (X, Y) body contour points at Z=0.45m (tucking cleanly into wheel-arch fenders!)
front_bumper_pts = [
    (2.248, 0.00),
    (2.226, 0.20),
    (2.182, 0.40),
    (2.118, 0.60),
    (2.082, 0.72),
    (2.028, 0.79),
    (1.945, 0.832),
    (1.830, 0.838),
]
build_contoured_bumper("Front_Bumper", front_bumper_pts, z_center=0.455, height=0.092,
                       thickness=0.065, mat_main=mat_chrome, mat_strip=mat_rubber, is_front=True)

# Front black rubber overriders mounted flush on the curved bumper at Y = ±0.32m (X ~ 2.20m)
for side_name, side in (("L", 1.0), ("R", -1.0)):
    yaw = side * math.radians(10.0)
    add_box(f"Front_Overrider_Chrome_{side_name}", (2.212, side * 0.32, 0.468),
            (0.055, 0.068, 0.140), mat_chrome, bevel=0.009, rot=(0, 0, yaw))
    add_box(f"Front_Overrider_Pad_{side_name}", (2.238, side * 0.325, 0.470),
            (0.030, 0.058, 0.132), mat_rubber, bevel=0.008, rot=(0, 0, yaw))

rear_bumper_pts = [
    (-2.242, 0.00),
    (-2.242, 0.20),
    (-2.234, 0.40),
    (-2.210, 0.60),
    (-2.185, 0.72),
    (-2.105, 0.79),
    (-1.950, 0.832),
    (-1.820, 0.838),
]
build_contoured_bumper("Rear_Bumper", rear_bumper_pts, z_center=0.455, height=0.095,
                       thickness=0.065, mat_main=mat_chrome, mat_strip=mat_rubber, is_front=False)

# Rear black rubber overriders mounted flush at Y = ±0.36m
for side_name, side in (("L", 1.0), ("R", -1.0)):
    add_box(f"Rear_Overrider_Chrome_{side_name}", (-2.256, side * 0.36, 0.468),
            (0.055, 0.068, 0.140), mat_chrome, bevel=0.009)
    add_box(f"Rear_Overrider_Pad_{side_name}", (-2.280, side * 0.36, 0.470),
            (0.030, 0.058, 0.132), mat_rubber, bevel=0.008)

# --- B. FLUSH-MOUNTED 1978 PEUGEOT 504 FRONT GRILLE + LION EMBLEM + SWEPT TWIN RECTANGULAR HEADLAMPS ---
# Grille sits cleanly tucked into the front nose cavity (Z=0.618..0.728, Y=-0.34..+0.34, X=2.125)
grille_x = 2.152
grille_z = 0.695
grille_h = 0.132
grille_w = 0.72

# Recessed matte-black grille backing tucked deep into the nose
add_box("Grille_Backing", (grille_x - 0.045, 0.0, grille_z), (0.11, grille_w + 0.04, grille_h), mat_rubber, bevel=0.004)

# Slim chrome surround frame (top & bottom)
add_box("Grille_Frame_Top", (grille_x + 0.015, 0.0, grille_z + grille_h * 0.5), (0.024, grille_w + 0.02, 0.011), mat_chrome, bevel=0.0025)
add_box("Grille_Frame_Bot", (grille_x + 0.015, 0.0, grille_z - grille_h * 0.5), (0.024, grille_w + 0.02, 0.011), mat_chrome, bevel=0.0025)

# 5 crisp black horizontal slats + 2 classic thin chrome horizontal accent bars
for i in range(5):
    tz = grille_z - grille_h * 0.38 + i * (grille_h * 0.76 / 4.0)
    add_box(f"Grille_Slat_{i}", (grille_x + 0.010, 0.0, tz), (0.022, grille_w, 0.007), mat_rubber, bevel=0.0015)
for idx, tz in enumerate((grille_z - 0.012, grille_z + 0.012)):
    add_box(f"Grille_ChromeBar_{idx}", (grille_x + 0.020, 0.0, tz), (0.012, grille_w - 0.01, 0.005), mat_chrome, bevel=0.001)

# Gold/Chrome Peugeot Lion Emblem centered on grille
add_box("Grille_Lion_Mount", (grille_x + 0.022, 0.0, grille_z), (0.018, 0.082, 0.094), mat_rubber, bevel=0.004)
add_textured_quad_box("Grille_Peugeot_Lion", (grille_x + 0.034, 0.0, grille_z),
                      thickness_x=0.006, width_y=0.076, height_z=0.088,
                      face_dir=1, mat_front=mat_lion_badge, mat_back=mat_gold)

# Classic chrome "504" hood badge bar flush on bonnet leading edge
add_box("Hood_Badge_504", (2.03, 0.0, 0.796), (0.016, 0.088, 0.012), mat_chrome, bevel=0.003)

# Swept Twin Rectangular Pininfarina-Style Glass Headlamps (angled cleanly to hug the curved nose!)
for side_name, side in (("L", 1.0), ("R", -1.0)):
    ang = math.radians(15.5)
    yaw = side * ang  # +Z rotation on left (+Y) aims outward normal (+X, +Y); -Z on right (-Y) aims (+X, -Y)
    hl_cx = 2.095
    hl_cy = side * 0.515
    hl_cz = 0.688
    # Direction along headlamp width (from inner to outer)
    ux = -math.sin(ang)
    uy = side * math.cos(ang)
    # Forward normal of headlamp face
    nx = math.cos(ang)
    ny = side * math.sin(ang)

    # Outer chrome headlamp bezel housing (extends deep backward into nose for zero gap)
    add_box(f"Headlamp_Bezel_{side_name}", (hl_cx - nx * 0.030, hl_cy - ny * 0.030, hl_cz),
            (0.095, 0.340, 0.118), mat_chrome, bevel=0.007, rot=(0, 0, yaw))
    # Dark interior recess
    add_box(f"Headlamp_Cavity_{side_name}", (hl_cx + nx * 0.004, hl_cy + ny * 0.004, hl_cz),
            (0.032, 0.322, 0.104), mat_rubber, bevel=0.003, rot=(0, 0, yaw))

    # Twin rectangular lamp pods (inner + outer per side)
    for pod_idx, offset in enumerate((-0.078, 0.078)):
        px = hl_cx + ux * offset
        py = hl_cy + uy * offset
        # Chrome reflector bowl
        add_box(f"Headlamp_Reflector_{side_name}_{pod_idx}", (px + nx * 0.008, py + ny * 0.008, hl_cz),
                (0.018, 0.140, 0.092), mat_chrome, bevel=0.004, rot=(0, 0, yaw))
        # Fluted Pininfarina rectangular glass lens
        add_textured_quad_box(f"Headlamp_Lens_{side_name}_{pod_idx}", (px + nx * 0.022, py + ny * 0.022, hl_cz),
                              thickness_x=0.010, width_y=0.144, height_z=0.096,
                              face_dir=1, mat_front=mat_headlamp_glass, mat_back=mat_headlamp_glass, rot=(0, 0, yaw))

# --- C. REAR TRUNK BADGE & EXHAUST PIPE ---
add_box("Rear_Badge_Peugeot", (-2.130, 0.0, 0.800), (0.014, 0.15, 0.014), mat_chrome, bevel=0.003)

bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.022, depth=0.22,
                                    location=(-2.12, -0.46, 0.27),
                                    rotation=(0, math.radians(90), 0))
exh = bpy.context.active_object
exh.name = "Exhaust_Tailpipe"
exh.data.materials.append(mat_steel)

# --- D. CLASSIC POLISHED CHROME PEUGEOT 504 HUBCAPS ON ALL 4 STEEL WHEELS ---
for wname, wc in wheel_centers.items():
    side = wc["side"]
    cap_y = wc["outer_y"] - side * 0.022
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.128, depth=0.024,
                                        location=(wc["cx"], cap_y, wc["cz"]),
                                        rotation=(math.radians(90), 0, 0))
    cap = bpy.context.active_object
    cap.name = f"Hubcap_{wname}"
    cap.data.materials.append(mat_chrome)
    cap.data.use_auto_smooth = True
    for p in cap.data.polygons:
        p.use_smooth = True

    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.056, depth=0.022,
                                        location=(wc["cx"], cap_y + side * 0.012, wc["cz"]),
                                        rotation=(math.radians(90), 0, 0))
    boss = bpy.context.active_object
    boss.name = f"Hubcap_Boss_{wname}"
    boss.data.materials.append(mat_chrome)
    boss.data.use_auto_smooth = True
    for p in boss.data.polygons:
        p.use_smooth = True

# --- E. AUTHENTIC ZIMBABWE LICENSE PLATES ("AAZ 5048") ---
# Front plate (WHITE): centered flush on front chrome bumper face
add_textured_quad_box(
    "Zimbabwe_Plate_Front_AAZ5048",
    center=(2.288, 0.0, 0.445),
    thickness_x=0.008, width_y=0.45, height_z=0.100,
    face_dir=1, mat_front=mat_plate_front, mat_back=mat_rubber
)

# Rear plate (YELLOW): centered flush in rear decklid recess
add_textured_quad_box(
    "Zimbabwe_Plate_Rear_AAZ5048",
    center=(-2.145, 0.0, 0.690),
    thickness_x=0.008, width_y=0.45, height_z=0.100,
    face_dir=-1, mat_front=mat_plate_rear, mat_back=mat_rubber
)

# Parent all vehicle meshes to veh_root
veh_meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
for o in veh_meshes:
    o.parent = veh_root

min_v = Vector((1e9, 1e9, 1e9))
max_v = Vector((-1e9, -1e9, -1e9))
for o in veh_meshes:
    for c in o.bound_box:
        wc = o.matrix_world @ Vector(c)
        for i in range(3):
            min_v[i] = min(min_v[i], wc[i])
            max_v[i] = max(max_v[i], wc[i])
dims = max_v - min_v
print(f"FINAL VEHICLE BBOX: min=({min_v.x:.3f}, {min_v.y:.3f}, {min_v.z:.3f}) max=({max_v.x:.3f}, {max_v.y:.3f}, {max_v.z:.3f})")
print(f"FINAL VEHICLE DIMS: L={dims.x:.3f}m, W={dims.y:.3f}m (incl. mirrors), H={dims.z:.3f}m")

bpy.ops.file.pack_all()

bpy.ops.object.select_all(action='DESELECT')
veh_root.select_set(True)
for o in veh_meshes:
    o.select_set(True)

bpy.ops.export_scene.gltf(
    filepath=OUT_GLB,
    export_format='GLB',
    use_selection=True,
    export_apply=True,
    export_materials='EXPORT',
    export_texcoords=True,
    export_normals=True,
)
print("Exported GLB:", OUT_GLB, "size:", os.path.getsize(OUT_GLB))
