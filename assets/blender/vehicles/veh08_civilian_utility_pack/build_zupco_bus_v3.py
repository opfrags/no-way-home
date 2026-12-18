import os
import math
import bpy
import bmesh
from mathutils import Vector, Matrix

TEX_DIR = "/tmp/veh_v3/zupco_bus"
OUT_DIR = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3"
os.makedirs(OUT_DIR, exist_ok=True)

GLB_PATH = os.path.join(OUT_DIR, "veh08_zupco_bus.glb")
RENDER_PATH = os.path.join(OUT_DIR, "preview_veh08_zupco_bus_v3.png")

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ==============================================================================
# 1. IMPORT BASE CC0 BUS MESH & NORMALIZE SCALE / GROUNDING
# ==============================================================================
bpy.ops.import_scene.obj(
    filepath="/tmp/veh_v3/extra_glbs/gazebo_bus/meshes/bus.obj",
    axis_forward="Y",
    axis_up="Z",
)
bus_obj = bpy.data.objects["bus"]
bus_obj.name = "ZUPCO_Bus_Body"
bus_obj.scale = (0.01, 0.01, 0.01)
bpy.context.view_layer.objects.active = bus_obj
bus_obj.select_set(True)
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

me = bus_obj.data
min_z = min(v.co.z for v in me.vertices)
for v in me.vertices:
    v.co.z -= min_z
me.update()

# Remove low-poly Wheels_01 polygons so we replace them with high-detail 3D wheels
bm = bmesh.new()
bm.from_mesh(me)
wheel_mat_idx = None
for i, m in enumerate(me.materials):
    if m and m.name == "Wheels_01":
        wheel_mat_idx = i
        break

if wheel_mat_idx is not None:
    to_del = [f for f in bm.faces if f.material_index == wheel_mat_idx]
    bmesh.ops.delete(bm, geom=to_del, context="FACES")
    # Clean loose verts
    loose_v = [v for v in bm.verts if not v.link_faces]
    if loose_v:
        bmesh.ops.delete(bm, geom=loose_v, context="VERTS")
bm.to_mesh(me)
bm.free()

# Smooth shading + auto-smooth for clean automotive clearcoat reflections
for p in me.polygons:
    p.use_smooth = True
me.use_auto_smooth = True
me.auto_smooth_angle = math.radians(38.0)
me.update()

# Remove unused Wheels_01 material slot from body
bus_obj.data.materials.clear()

# ==============================================================================
# 2. PHOTOREALISTIC AUTOMOTIVE PBR MATERIALS
# ==============================================================================
def load_img(path, colorspace="sRGB"):
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    img.pack()
    return img

def make_body_material():
    mat = bpy.data.materials.new("ZUPCO_Coach_Paint_PBR")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Clearcoat"].default_value = 1.0
    bsdf.inputs["Clearcoat Roughness"].default_value = 0.03
    bsdf.inputs["Specular"].default_value = 0.65

    tex_col = nt.nodes.new("ShaderNodeTexImage")
    tex_col.image = load_img(f"{TEX_DIR}/zupco_bus_2k.png", "sRGB")

    tex_rough = nt.nodes.new("ShaderNodeTexImage")
    tex_rough.image = load_img(f"{TEX_DIR}/zupco_bus_rough_2k.png", "Non-Color")

    tex_metal = nt.nodes.new("ShaderNodeTexImage")
    tex_metal.image = load_img(f"{TEX_DIR}/zupco_bus_metal_2k.png", "Non-Color")

    nt.links.new(tex_col.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex_rough.outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(tex_metal.outputs["Color"], bsdf.inputs["Metallic"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat

def make_simple_pbr(name, color, metallic=0.0, roughness=0.4, clearcoat=0.0, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Clearcoat"].default_value = clearcoat
    if emission is not None:
        bsdf.inputs["Emission"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat

def make_decal_material(name, img_path, roughness=0.14, clearcoat=1.0, alpha_blend=True, emission_strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Clearcoat"].default_value = clearcoat
    bsdf.inputs["Clearcoat Roughness"].default_value = 0.03

    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = load_img(img_path, "sRGB")
    tex.extension = "CLIP"

    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha_blend:
        nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
        mat.blend_method = "BLEND"
    if emission_strength > 0.0:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat

mat_body = make_body_material()
bus_obj.data.materials.append(mat_body)

mat_rubber = make_simple_pbr("Tire_Rubber_PBR", (0.022, 0.023, 0.025), metallic=0.0, roughness=0.74)
mat_rim = make_simple_pbr("Bus_Silver_Rim_PBR", (0.78, 0.80, 0.82), metallic=0.88, roughness=0.22, clearcoat=0.3)
mat_chrome = make_simple_pbr("Chrome_Trim_PBR", (0.92, 0.94, 0.96), metallic=0.98, roughness=0.06)
mat_dark_steel = make_simple_pbr("Dark_Steel_Brake_PBR", (0.05, 0.055, 0.06), metallic=0.75, roughness=0.45)
mat_matte_black = make_simple_pbr("Matte_Black_Trim_PBR", (0.025, 0.027, 0.03), metallic=0.05, roughness=0.52)
mat_amber_led = make_simple_pbr("Amber_Marker_LED", (1.0, 0.52, 0.02), metallic=0.0, roughness=0.12, clearcoat=1.0, emission=(1.0, 0.48, 0.02), emission_strength=3.5)
mat_drl_white = make_simple_pbr("White_DRL_LED", (0.95, 0.98, 1.0), metallic=0.0, roughness=0.08, clearcoat=1.0, emission=(0.95, 0.98, 1.0), emission_strength=3.0)

mat_side_logo = make_decal_material("ZUPCO_Side_Logo", f"{TEX_DIR}/side_logo_zupco.png", roughness=0.14, clearcoat=1.0, alpha_blend=True)
mat_front_brow = make_decal_material("ZUPCO_Front_Brow", f"{TEX_DIR}/front_brow_zupco.png", roughness=0.14, clearcoat=1.0, alpha_blend=True)
mat_led_sign = make_decal_material("ZUPCO_LED_Sign", f"{TEX_DIR}/led_sign.png", roughness=0.06, clearcoat=1.0, alpha_blend=False, emission_strength=6.0)
mat_plate_front = make_decal_material("ZW_Plate_Front", f"{TEX_DIR}/plate_front.png", roughness=0.25, clearcoat=0.4, alpha_blend=False)
mat_plate_rear = make_decal_material("ZW_Plate_Rear", f"{TEX_DIR}/plate_rear.png", roughness=0.25, clearcoat=0.4, alpha_blend=False)

# Create root empty to organize exported bus cleanly
bus_root = bpy.data.objects.new("VEH08_ZUPCO_Bus_Root", None)
scene.collection.objects.link(bus_root)
bus_obj.parent = bus_root

# ==============================================================================
# 3. HIGH-DETAIL 3D COACH WHEELS (GROUNDED EXACTLY AT Z = 0.000)
# ==============================================================================
def build_coach_wheel(name, center, is_left=True, is_rear=False):
    cx, cy, cz = center
    # Tire outer radius = cz (0.590 m) -> bottom touches Z = 0.000 exactly!
    R_outer = cz
    R_rim = 0.335
    width = 0.34
    side_sign = -1.0 if is_left else 1.0  # outward facing X direction

    w_root = bpy.data.objects.new(name, None)
    w_root.location = (cx, cy, cz)
    scene.collection.objects.link(w_root)
    w_root.parent = bus_root

    # --- A. TIRE (Lathed profile around X-axis) ---
    bm = bmesh.new()
    segs = 48
    # Cross-section (x_local, r) from inner bead -> inner sidewall -> tread -> outer sidewall -> outer bead
    hw = width * 0.5
    profile = [
        (-hw * 0.82, R_rim - 0.01),
        (-hw * 0.96, R_rim + 0.06),
        (-hw * 1.00, (R_rim + R_outer) * 0.52),
        (-hw * 0.95, R_outer - 0.045),
        (-hw * 0.80, R_outer),
        (-hw * 0.35, R_outer),
        (-hw * 0.30, R_outer - 0.008),  # tread groove
        (-hw * 0.25, R_outer),
        (hw * 0.25, R_outer),
        (hw * 0.30, R_outer - 0.008),   # tread groove
        (hw * 0.35, R_outer),
        (hw * 0.80, R_outer),
        (hw * 0.95, R_outer - 0.045),
        (hw * 1.00, (R_rim + R_outer) * 0.52),
        (hw * 0.96, R_rim + 0.06),
        (hw * 0.82, R_rim - 0.01),
    ]
    rings = []
    for i in range(segs):
        ang = 2.0 * math.pi * i / segs
        ca, sa = math.cos(ang), math.sin(ang)
        ring = []
        for lx, r in profile:
            ring.append(bm.verts.new((lx, r * ca, r * sa)))
        rings.append(ring)
    for i in range(segs):
        r1 = rings[i]
        r2 = rings[(i + 1) % segs]
        for j in range(len(profile) - 1):
            bm.faces.new((r1[j], r2[j], r2[j + 1], r1[j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    t_me = bpy.data.meshes.new(f"{name}_TireMesh")
    bm.to_mesh(t_me)
    bm.free()
    for p in t_me.polygons:
        p.use_smooth = True
    t_me.use_auto_smooth = True
    t_me.auto_smooth_angle = math.radians(45)
    t_me.materials.append(mat_rubber)
    t_obj = bpy.data.objects.new(f"{name}_Tire", t_me)
    scene.collection.objects.link(t_obj)
    t_obj.parent = w_root

    # --- B. SILVER COACH RIM (Deep dish on rear, convex-dished on front) ---
    bm = bmesh.new()
    dish_depth = 0.14 if is_rear else 0.075
    rim_lip = side_sign * (hw * 0.84)
    rim_face = side_sign * (hw * 0.84 - dish_depth)
    rim_back = -side_sign * (hw * 0.78)
    rim_prof = [
        (rim_back, R_rim * 0.96),
        (rim_lip, R_rim * 0.99),
        (rim_lip + side_sign * 0.012, R_rim * 0.95),
        (rim_lip - side_sign * 0.015, R_rim * 0.86),
        (rim_face, R_rim * 0.76),
        (rim_face + side_sign * (0.04 if not is_rear else 0.06), R_rim * 0.42),
        (rim_face + side_sign * (0.05 if not is_rear else 0.075), R_rim * 0.24),
        (rim_face + side_sign * (0.055 if not is_rear else 0.08), 0.005),
    ]
    rings = []
    for i in range(segs):
        ang = 2.0 * math.pi * i / segs
        ca, sa = math.cos(ang), math.sin(ang)
        rings.append([bm.verts.new((lx, r * ca, r * sa)) for lx, r in rim_prof])
    for i in range(segs):
        r1 = rings[i]
        r2 = rings[(i + 1) % segs]
        for j in range(len(rim_prof) - 1):
            bm.faces.new((r1[j], r2[j], r2[j + 1], r1[j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    r_me = bpy.data.meshes.new(f"{name}_RimMesh")
    bm.to_mesh(r_me)
    bm.free()
    for p in r_me.polygons:
        p.use_smooth = True
    r_me.use_auto_smooth = True
    r_me.auto_smooth_angle = math.radians(38)
    r_me.materials.append(mat_rim)
    r_obj = bpy.data.objects.new(f"{name}_Rim", r_me)
    scene.collection.objects.link(r_obj)
    r_obj.parent = w_root

    # --- C. 10 DARK VENT SLOTS + 10 CHROME LUG NUTS ---
    vent_bm = bmesh.new()
    lug_bm = bmesh.new()
    for k in range(10):
        ang = 2.0 * math.pi * k / 10.0
        # Dark vent circle recessed into rim face
        vy = math.cos(ang) * (R_rim * 0.62)
        vz = math.sin(ang) * (R_rim * 0.62)
        vx = rim_face + side_sign * 0.025
        m_v = Matrix.Translation((vx, vy, vz)) @ Matrix.Rotation(math.pi / 2.0, 4, "Y")
        bmesh.ops.create_cone(vent_bm, cap_ends=True, cap_tris=False, segments=12, radius1=0.032, radius2=0.032, depth=0.018, matrix=m_v)

        # Chrome lug nut
        ly = math.cos(ang + math.pi / 10.0) * (R_rim * 0.34)
        lz = math.sin(ang + math.pi / 10.0) * (R_rim * 0.34)
        lx = rim_face + side_sign * (0.052 if not is_rear else 0.072)
        m_l = Matrix.Translation((lx, ly, lz)) @ Matrix.Rotation(math.pi / 2.0, 4, "Y")
        bmesh.ops.create_cone(lug_bm, cap_ends=True, cap_tris=False, segments=6, radius1=0.016, radius2=0.015, depth=0.024, matrix=m_l)

    v_me = bpy.data.meshes.new(f"{name}_VentsMesh")
    vent_bm.to_mesh(v_me)
    vent_bm.free()
    v_me.materials.append(mat_dark_steel)
    v_obj = bpy.data.objects.new(f"{name}_Vents", v_me)
    scene.collection.objects.link(v_obj)
    v_obj.parent = w_root

    l_me = bpy.data.meshes.new(f"{name}_LugsMesh")
    lug_bm.to_mesh(l_me)
    lug_bm.free()
    l_me.materials.append(mat_chrome)
    l_obj = bpy.data.objects.new(f"{name}_Lugs", l_me)
    scene.collection.objects.link(l_obj)
    l_obj.parent = w_root

build_coach_wheel("Wheel_FL", (-1.086, -3.242, 0.590), is_left=True, is_rear=False)
build_coach_wheel("Wheel_FR", (1.086, -3.242, 0.590), is_left=False, is_rear=False)
build_coach_wheel("Wheel_RL", (-1.086, 2.764, 0.590), is_left=True, is_rear=True)
build_coach_wheel("Wheel_RR", (1.086, 2.764, 0.590), is_left=False, is_rear=True)

# ==============================================================================
# 4. SURFACE-PROJECTED FLUSH LIVERY PANELS, LED SIGN & ZIMBABWE PLATES
# ==============================================================================
def make_projected_panel(name, u_vals, v_vals, ray_fn, normal_offset, mat, flip_u=False):
    """
    Creates a smooth grid mesh whose vertices are raycast onto bus_obj + normal_offset.
    ray_fn(u_coord, v_coord) -> (origin_vec, dir_vec)
    """
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    nu, nv = len(u_vals), len(v_vals)
    grid = []
    for iv, vc in enumerate(v_vals):
        row = []
        for iu, uc in enumerate(u_vals):
            orig, direction = ray_fn(uc, vc)
            hit, loc, norm, _ = bus_obj.ray_cast(orig, direction)
            if hit:
                pt = loc + norm.normalized() * normal_offset
            else:
                pt = orig + direction.normalized() * 0.5
            row.append(bm.verts.new(pt))
        grid.append(row)

    for iv in range(nv - 1):
        for iu in range(nu - 1):
            v00 = grid[iv][iu]
            v10 = grid[iv][iu + 1]
            v11 = grid[iv + 1][iu + 1]
            v01 = grid[iv + 1][iu]
            f = bm.faces.new((v00, v10, v11, v01))
            u0 = iu / (nu - 1)
            u1 = (iu + 1) / (nu - 1)
            if flip_u:
                u0, u1 = 1.0 - u0, 1.0 - u1
            w0 = iv / (nv - 1)
            w1 = (iv + 1) / (nv - 1)
            uvs = [(u0, w0), (u1, w0), (u1, w1), (u0, w1)]
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = (1.0 - uv[0], uv[1])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p_me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(p_me)
    bm.free()
    for p in p_me.polygons:
        p.use_smooth = True
    p_me.materials.append(mat)
    p_obj = bpy.data.objects.new(name, p_me)
    scene.collection.objects.link(p_obj)
    p_obj.parent = bus_root
    return p_obj

def linspace(a, b, n):
    return [a + (b - a) * i / (n - 1) for i in range(n)]

# A. Left Side (-X) ZUPCO Branding Panel (facing -X, looking at left side: front=-Y is LEFT, rear=+Y is RIGHT)
make_projected_panel(
    "ZUPCO_Side_Logo_Left",
    u_vals=linspace(-0.25, -3.25, 16),   # +Y (left) -> -Y (right) when viewing -X side
    v_vals=linspace(1.62, 2.26, 6),     # crisp white upper side panel above gold swoosh
    ray_fn=lambda y, z: (Vector((-3.0, y, z)), Vector((1.0, 0.0, 0.0))),
    normal_offset=0.005,
    mat=mat_side_logo,
    flip_u=False,
)

# B. Right Side (+X) ZUPCO Branding Panel (facing +X, looking at right side: rear=+Y is LEFT, front=-Y is RIGHT)
make_projected_panel(
    "ZUPCO_Side_Logo_Right",
    u_vals=linspace(-3.25, -0.25, 16),   # -Y (left) -> +Y (right) when viewing +X side
    v_vals=linspace(1.62, 2.26, 6),
    ray_fn=lambda y, z: (Vector((3.0, y, z)), Vector((-1.0, 0.0, 0.0))),
    normal_offset=0.005,
    mat=mat_side_logo,
    flip_u=False,
)

# C. Front Brow "ZUPCO" Header (facing -Y: looking at front, +X is LEFT, -X is RIGHT!)
make_projected_panel(
    "ZUPCO_Front_Brow_Logo",
    u_vals=linspace(-0.82, 0.82, 16),   # -X (left) -> +X (right) when viewing front (-Y)
    v_vals=linspace(3.16, 3.42, 8),
    ray_fn=lambda x, z: (Vector((x, -8.0, z)), Vector((0.0, 1.0, 0.0))),
    normal_offset=0.008,
    mat=mat_front_brow,
    flip_u=False,
)

# D. Amber LED Destination Sign "42 HARARE CBD - HIGHFIELD" at top of windshield
# Black bezel backing slightly larger than LED screen
make_projected_panel(
    "LED_Sign_Bezel",
    u_vals=linspace(0.92, -0.92, 14),
    v_vals=linspace(2.70, 3.01, 6),
    ray_fn=lambda x, z: (Vector((x, -8.0, z)), Vector((0.0, 1.0, 0.0))),
    normal_offset=0.006,
    mat=mat_matte_black,
)
make_projected_panel(
    "LED_Sign_Display",
    u_vals=linspace(-0.88, 0.88, 16),
    v_vals=linspace(2.73, 2.98, 6),
    ray_fn=lambda x, z: (Vector((x, -8.0, z)), Vector((0.0, 1.0, 0.0))),
    normal_offset=0.011,
    mat=mat_led_sign,
)

# E. Front White Zimbabwe License Plate "AFC 2841" + 3D Black Plate Frame
make_projected_panel(
    "Plate_Front_Frame",
    u_vals=linspace(-0.315, 0.315, 8),
    v_vals=linspace(0.515, 0.685, 4),
    ray_fn=lambda x, z: (Vector((x, -8.0, z)), Vector((0.0, 1.0, 0.0))),
    normal_offset=0.008,
    mat=mat_matte_black,
)
make_projected_panel(
    "Plate_Front_ZW",
    u_vals=linspace(-0.300, 0.300, 8),
    v_vals=linspace(0.528, 0.672, 4),
    ray_fn=lambda x, z: (Vector((x, -8.0, z)), Vector((0.0, 1.0, 0.0))),
    normal_offset=0.014,
    mat=mat_plate_front,
)

# F. Rear Yellow Zimbabwe License Plate "AFC 2841" + 3D Black Plate Frame (facing +Y: -X is LEFT, +X is RIGHT)
make_projected_panel(
    "Plate_Rear_Frame",
    u_vals=linspace(-0.285, 0.285, 8),
    v_vals=linspace(0.585, 0.745, 4),
    ray_fn=lambda x, z: (Vector((x, 8.0, z)), Vector((0.0, -1.0, 0.0))),
    normal_offset=0.008,
    mat=mat_matte_black,
)
make_projected_panel(
    "Plate_Rear_ZW",
    u_vals=linspace(0.300, -0.300, 8),
    v_vals=linspace(0.598, 0.742, 4),
    ray_fn=lambda x, z: (Vector((x, 8.0, z)), Vector((0.0, -1.0, 0.0))),
    normal_offset=0.014,
    mat=mat_plate_rear,
)

# ==============================================================================
# 5. 3D AUTOMOTIVE HARDWARE DETAILS (CHROME GRILLE BAR, WIPERS, MARKER LIGHTS)
# ==============================================================================
# Front Chrome Trim Bar across nose below windshield
make_projected_panel(
    "Front_Chrome_Bar",
    u_vals=linspace(0.86, -0.86, 16),
    v_vals=linspace(0.95, 1.01, 3),
    ray_fn=lambda x, z: (Vector((x, -8.0, z)), Vector((0.0, 1.0, 0.0))),
    normal_offset=0.012,
    mat=mat_chrome,
)

# Front LED DRL accent strips under headlights
for sx in [-1.0, 1.0]:
    x0, x1 = (0.56, 1.02) if sx > 0 else (-1.02, -0.56)
    make_projected_panel(
        f"Front_DRL_{'R' if sx > 0 else 'L'}",
        u_vals=linspace(x1, x0, 6),
        v_vals=linspace(0.84, 0.87, 2),
        ray_fn=lambda x, z: (Vector((x, -8.0, z)), Vector((0.0, 1.0, 0.0))),
        normal_offset=0.012,
        mat=mat_drl_white,
    )

# Twin Articulated Windshield Wipers resting at base of front windshield
def add_wiper(name, pivot_x, tip_x, pivot_z=1.36, tip_z=1.56):
    bm = bmesh.new()
    pts = []
    for i in range(6):
        t = i / 5.0
        x = pivot_x + (tip_x - pivot_x) * t
        z = pivot_z + (tip_z - pivot_z) * (t ** 0.85)
        hit, loc, norm, _ = bus_obj.ray_cast(Vector((x, -8.0, z)), Vector((0.0, 1.0, 0.0)))
        if hit:
            pts.append(loc + norm.normalized() * 0.022)
    for i in range(len(pts) - 1):
        p0, p1 = pts[i], pts[i + 1]
        dv = p1 - p0
        length = dv.length
        if length < 1e-4:
            continue
        mid = (p0 + p1) * 0.5
        rot = dv.normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
        m = Matrix.Translation(mid) @ rot
        bmesh.ops.create_cube(bm, size=1.0, matrix=m @ Matrix.Diagonal((0.018, 0.024, length, 1.0)))
    w_me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(w_me)
    bm.free()
    w_me.materials.append(mat_matte_black)
    w_obj = bpy.data.objects.new(name, w_me)
    scene.collection.objects.link(w_obj)
    w_obj.parent = bus_root

add_wiper("Wiper_Left", -0.10, -0.92, 1.56, 1.72)
add_wiper("Wiper_Right", 0.10, 0.92, 1.56, 1.72)

# Amber LED Side Marker Lights (4 per side) & 3 Front Roof Clearance Lamps
bm_m = bmesh.new()
for sx in [-1.0, 1.0]:
    for my in [-4.8, -1.2, 1.1, 4.6]:
        hit, loc, norm, _ = bus_obj.ray_cast(Vector((sx * 3.0, my, 0.62)), Vector((-sx, 0.0, 0.0)))
        if hit:
            pt = loc + norm.normalized() * 0.010
            m = Matrix.Translation(pt) @ Matrix.Diagonal((0.018, 0.10, 0.036, 1.0))
            bmesh.ops.create_cube(bm_m, size=1.0, matrix=m)
for mx in [-0.72, 0.0, 0.72]:
    hit, loc, norm, _ = bus_obj.ray_cast(Vector((mx, -8.0, 3.38)), Vector((0.0, 1.0, 0.0)))
    if hit:
        pt = loc + norm.normalized() * 0.015
        m = Matrix.Translation(pt) @ Matrix.Diagonal((0.08, 0.025, 0.028, 1.0))
        bmesh.ops.create_cube(bm_m, size=1.0, matrix=m)
m_me = bpy.data.meshes.new("Marker_Lights_Mesh")
bm_m.to_mesh(m_me)
bm_m.free()
m_me.materials.append(mat_amber_led)
m_obj = bpy.data.objects.new("Marker_Lights", m_me)
scene.collection.objects.link(m_obj)
m_obj.parent = bus_root

# ==============================================================================
# 6. EXPORT CLEAN SELF-CONTAINED GLB (ONLY VEHICLE HIERARCHY)
# ==============================================================================
bpy.ops.object.select_all(action="DESELECT")
def select_hierarchy(o):
    o.select_set(True)
    for ch in o.children:
        select_hierarchy(ch)
select_hierarchy(bus_root)

bpy.ops.export_scene.gltf(
    filepath=GLB_PATH,
    export_format="GLB",
    use_selection=True,
    export_apply=True,
    export_yup=True,
    export_materials="EXPORT",
)
print(f"Exported GLB to {GLB_PATH} ({os.path.getsize(GLB_PATH) / 1024:.1f} KB)")

# ==============================================================================
# 7. PHOTOREALISTIC HARARE ASPHALT ROAD & CYCLES HERO PREVIEW RENDER
# ==============================================================================
# Ground plane: Realistic Harare asphalt road with subtle aggregate bump & lane line
bpy.ops.mesh.primitive_plane_add(size=120.0, location=(0.0, 0.0, 0.0))
road = bpy.context.active_object
road.name = "Harare_Asphalt_Road"

mat_road = bpy.data.materials.new("Harare_Asphalt_PBR")
mat_road.use_nodes = True
nt = mat_road.node_tree
nt.nodes.clear()
out = nt.nodes.new("ShaderNodeOutputMaterial")
bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
bsdf.inputs["Specular"].default_value = 0.35

tex_coord = nt.nodes.new("ShaderNodeTexCoord")
# Fine asphalt aggregate noise
noise_fine = nt.nodes.new("ShaderNodeTexNoise")
noise_fine.inputs["Scale"].default_value = 180.0
noise_fine.inputs["Detail"].default_value = 12.0
noise_fine.inputs["Roughness"].default_value = 0.72

# Medium weathered tarmac blotches
noise_med = nt.nodes.new("ShaderNodeTexNoise")
noise_med.inputs["Scale"].default_value = 6.5
noise_med.inputs["Detail"].default_value = 6.0

mix_n = nt.nodes.new("ShaderNodeMixRGB")
mix_n.blend_type = "MIX"
mix_n.inputs["Fac"].default_value = 0.45

ramp_col = nt.nodes.new("ShaderNodeValToRGB")
ramp_col.color_ramp.elements[0].position = 0.25
ramp_col.color_ramp.elements[0].color = (0.042, 0.044, 0.047, 1.0)
ramp_col.color_ramp.elements[1].position = 0.78
ramp_col.color_ramp.elements[1].color = (0.105, 0.106, 0.108, 1.0)

ramp_rough = nt.nodes.new("ShaderNodeValToRGB")
ramp_rough.color_ramp.elements[0].position = 0.2
ramp_rough.color_ramp.elements[0].color = (0.68, 0.68, 0.68, 1.0)
ramp_rough.color_ramp.elements[1].position = 0.85
ramp_rough.color_ramp.elements[1].color = (0.90, 0.90, 0.90, 1.0)

bump = nt.nodes.new("ShaderNodeBump")
bump.inputs["Strength"].default_value = 0.18
bump.inputs["Distance"].default_value = 0.008

nt.links.new(tex_coord.outputs["Object"], noise_fine.inputs["Vector"])
nt.links.new(tex_coord.outputs["Object"], noise_med.inputs["Vector"])
nt.links.new(noise_fine.outputs["Fac"], mix_n.inputs["Color1"])
nt.links.new(noise_med.outputs["Fac"], mix_n.inputs["Color2"])
nt.links.new(mix_n.outputs["Color"], ramp_col.inputs["Fac"])
nt.links.new(mix_n.outputs["Color"], ramp_rough.inputs["Fac"])
nt.links.new(noise_fine.outputs["Fac"], bump.inputs["Height"])
nt.links.new(ramp_col.outputs["Color"], bsdf.inputs["Base Color"])
nt.links.new(ramp_rough.outputs["Color"], bsdf.inputs["Roughness"])
nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
road.data.materials.append(mat_road)

# Crisp painted Harare road yellow shoulder line & white dashed center line
mat_line_yel = make_simple_pbr("Road_Yellow_Line", (0.72, 0.56, 0.10), roughness=0.78)
mat_line_wht = make_simple_pbr("Road_White_Line", (0.76, 0.76, 0.74), roughness=0.78)

bpy.ops.mesh.primitive_plane_add(size=1.0, location=(-2.45, 0.0, 0.003))
yl = bpy.context.active_object
yl.scale = (0.14, 80.0, 1.0)
yl.data.materials.append(mat_line_yel)

for dy in range(-28, 32, 7):
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=(2.65, float(dy), 0.003))
    wl = bpy.context.active_object
    wl.scale = (0.14, 3.0, 1.0)
    wl.data.materials.append(mat_line_wht)

# World: Nishita Sky Texture (sun_elevation=32 deg)
world = bpy.data.worlds.new("Harare_Nishita_Sky")
scene.world = world
world.use_nodes = True
wnt = world.node_tree
wnt.nodes.clear()
w_out = wnt.nodes.new("ShaderNodeOutputWorld")
w_bg = wnt.nodes.new("ShaderNodeBackground")
w_bg.inputs["Strength"].default_value = 0.22
sky = wnt.nodes.new("ShaderNodeTexSky")
sky.sky_type = "NISHITA"
sky.sun_disc = True
sky.sun_elevation = math.radians(32.0)
# Angle sun to illuminate BOTH the front (-Y) and visible left side (-X) warmly!
sky.sun_rotation = math.radians(142.0)
sky.altitude = 1480.0  # Harare altitude ~1480m!
sky.air_density = 1.0
sky.dust_density = 1.15
wnt.links.new(sky.outputs["Color"], w_bg.inputs["Color"])
wnt.links.new(w_bg.outputs["Background"], w_out.inputs["Surface"])

# Hero Front-3/4 Camera (seeing front windshield, LED sign, ZUPCO brow, white plate AFC 2841, AND full left side!)
cam_data = bpy.data.cameras.new("Hero_Cam")
cam_data.lens = 48.0
cam_data.clip_start = 0.1
cam_data.clip_end = 500.0
cam_obj = bpy.data.objects.new("Hero_Cam", cam_data)
scene.collection.objects.link(cam_obj)
cam_pos = Vector((-8.8, -13.2, 2.35))
target = Vector((0.15, -0.75, 1.72))
cam_obj.location = cam_pos
direction = target - cam_pos
cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
scene.camera = cam_obj

import sys
FAST_MODE = "--fast" in sys.argv

# Cycles Render Settings (exact user specification)
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 16 if FAST_MODE else 64
scene.cycles.use_adaptive_sampling = True
scene.cycles.adaptive_threshold = 0.05 if FAST_MODE else 0.03
scene.cycles.time_limit = 35 if FAST_MODE else 360
try:
    scene.cycles.use_denoising = True
    scene.cycles.denoiser = "OPENIMAGEDENOISE"
except TypeError:
    scene.cycles.use_denoising = False
scene.cycles.max_bounces = 4
scene.cycles.diffuse_bounces = 2
scene.cycles.glossy_bounces = 2
scene.cycles.transmission_bounces = 1
scene.cycles.transparent_max_bounces = 4
scene.cycles.caustics_reflective = False
scene.cycles.caustics_refractive = False

scene.view_settings.view_transform = "Filmic"
scene.view_settings.look = "Medium High Contrast"
scene.view_settings.exposure = -1.55

scene.render.resolution_x = 800 if FAST_MODE else 1600
scene.render.resolution_y = 450 if FAST_MODE else 900
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = os.path.join(TEX_DIR, "qa_fast.png") if FAST_MODE else RENDER_PATH

print("Rendering Cycles preview...")
bpy.ops.render.render(write_still=True)
print(f"Saved preview render to {RENDER_PATH}")
