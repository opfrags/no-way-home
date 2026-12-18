import bpy
import bmesh
import math
import mathutils
import os

# Paths
BASE_GLB = "/tmp/veh_v3/openx/extracted/vehicles/volvo_v60_polestar_2013/volvo_v60_polestar_2013.glb"
FRONT_PLATE_IMG = "/tmp/veh_v3/toyota_wish/plate_front_aeg4812.png"
REAR_PLATE_IMG = "/tmp/veh_v3/toyota_wish/plate_rear_aeg4812.png"
OUT_GLB = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3/veh08_toyota_wish.glb"
OUT_PNG = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3/preview_veh08_toyota_wish_v3.png"

os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)

# 1. Clean scene & import base GLB
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=BASE_GLB)

# Remove old Volvo branding and old EU license plates
for name in ["Branding_Static", "License_Plate_0", "License_Plate_1"]:
    if name in bpy.data.objects:
        obj = bpy.data.objects[name]
        bpy.data.objects.remove(obj, do_unlink=True)

# Apply all existing parent transforms cleanly so every mesh is in world space
bpy.ops.object.select_all(action='DESELECT')
for obj in list(bpy.data.objects):
    if obj.type == 'MESH':
        obj.select_set(True)
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# Remove empty nodes left from glTF import
for obj in list(bpy.data.objects):
    if obj.type == 'EMPTY':
        bpy.data.objects.remove(obj, do_unlink=True)

# 2. Scale to Toyota Wish proportions: 4.56m L x 1.70m W (body) x 1.59m H
# Original dims: X=[-2.338, 2.338] (L=4.676), Body Y=[-0.916, 0.916] (W=1.832), Z=[0.0, 1.494] (H=1.494)
SX = 4.56 / 4.676       # 0.97519
SY = 1.70 / 1.832       # 0.92795
SZ = 1.59 / 1.494       # 1.06426

wheel_names = {"Wheel_0_0", "Wheel_0_1", "Wheel_1_0", "Wheel_1_1"}
caliper_names = {"Brake_Caliper_0_0", "Brake_Caliper_0_1", "Brake_Caliper_1_0", "Brake_Caliper_1_1"}

def get_world_bbox(obj):
    bmin = [1e9, 1e9, 1e9]
    bmax = [-1e9, -1e9, -1e9]
    for v in obj.data.vertices:
        w = obj.matrix_world @ v.co
        for i in range(3):
            bmin[i] = min(bmin[i], w[i])
            bmax[i] = max(bmax[i], w[i])
    return bmin, bmax

# First record wheel centers so calipers match their exact wheel
wheel_scale_xz = 1.00  # keep wheels crisp circular & well-proportioned for MPV arches
for obj in bpy.data.objects:
    if obj.type != 'MESH':
        continue
    if obj.name in wheel_names or obj.name in caliper_names:
        bmin, bmax = get_world_bbox(obj)
        cx = 0.5 * (bmin[0] + bmax[0])
        cy = 0.5 * (bmin[1] + bmax[1])
        cz = 0.5 * (bmin[2] + bmax[2])
        # Find wheel radius reference (0.319m for wheels)
        new_cx = cx * SX
        new_cy = cy * SY
        for v in obj.data.vertices:
            dx = (v.co.x - cx) * wheel_scale_xz
            dy = (v.co.y - cy) * SY
            dz = (v.co.z - cz) * wheel_scale_xz
            # Keep bottom of wheel at Z=0 (original wheel center z is 0.319)
            v.co.x = new_cx + dx
            v.co.y = new_cy + dy
            v.co.z = (cz * wheel_scale_xz) + dz
        obj.data.update()
    else:
        for v in obj.data.vertices:
            v.co.x *= SX
            v.co.y *= SY
            v.co.z *= SZ
        obj.data.update()

# Ground wheels strictly at Z=0.000
min_wheel_z = min(get_world_bbox(bpy.data.objects[w])[0][2] for w in wheel_names)
if abs(min_wheel_z) > 1e-6:
    for obj in bpy.data.objects:
        if obj.type == 'MESH':
            for v in obj.data.vertices:
                v.co.z -= min_wheel_z
            obj.data.update()

# 3. Helper for Principled BSDF material setup
def reset_principled(mat, base_color, metallic=0.0, roughness=0.5, specular=0.5,
                     clearcoat=0.0, clearcoat_roughness=0.03, ior=1.45,
                     transmission=0.0, alpha=1.0, emission=None, emission_strength=0.0):
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (400, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (0, 0)
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular" in bsdf.inputs:
        bsdf.inputs["Specular"].default_value = specular
    if "Clearcoat" in bsdf.inputs:
        bsdf.inputs["Clearcoat"].default_value = clearcoat
    if "Clearcoat Roughness" in bsdf.inputs:
        bsdf.inputs["Clearcoat Roughness"].default_value = clearcoat_roughness
    bsdf.inputs["IOR"].default_value = ior
    bsdf.inputs["Transmission"].default_value = transmission
    bsdf.inputs["Alpha"].default_value = alpha
    if emission is not None and "Emission" in bsdf.inputs:
        bsdf.inputs["Emission"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return nt, bsdf

# 4. Customize Materials for Toyota Wish Metallic Silver (1F7 Classic Silver Metallic)
if "Body" in bpy.data.materials:
    nt, bsdf = reset_principled(
        bpy.data.materials["Body"],
        base_color=(0.50, 0.52, 0.56, 1.0),  # Rich Toyota 1F7 Classic Silver Metallic
        metallic=0.82,
        roughness=0.19,
        specular=0.55,
        clearcoat=1.0,
        clearcoat_roughness=0.03,
        ior=1.52
    )
    # Subtle micro metallic flake normal for photorealistic Cycles reflections
    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-600, -250)
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.location = (-400, -250)
    vor.inputs["Scale"].default_value = 950.0
    bump = nt.nodes.new("ShaderNodeBump")
    bump.location = (-200, -250)
    bump.inputs["Strength"].default_value = 0.008
    bump.inputs["Distance"].default_value = 0.001
    nt.links.new(tex_coord.outputs["Object"], vor.inputs["Vector"])
    nt.links.new(vor.outputs["Distance"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

# Front Windshield & Front Side Windows: lightly tinted clear automotive glass
if "Body_Glass" in bpy.data.materials:
    mat_fg = bpy.data.materials["Body_Glass"]
    reset_principled(
        mat_fg,
        base_color=(0.14, 0.19, 0.21, 1.0),
        metallic=0.0,
        roughness=0.02,
        specular=0.75,
        clearcoat=1.0,
        clearcoat_roughness=0.01,
        ior=1.52,
        transmission=0.74,
        alpha=0.42
    )
    mat_fg.blend_method = 'BLEND'

# Dark Smoked Rear Privacy Glass (signature JDM Toyota Wish feature)
mat_privacy = bpy.data.materials.new("Rear_Privacy_Glass")
reset_principled(
    mat_privacy,
    base_color=(0.006, 0.008, 0.011, 1.0),
    metallic=0.08,
    roughness=0.015,
    specular=0.95,
    clearcoat=1.0,
    clearcoat_roughness=0.01,
    ior=1.52,
    transmission=0.06,
    alpha=0.96
)
mat_privacy.blend_method = 'BLEND'

# Assign Rear_Privacy_Glass to rear doors, tailgate, and rear quarter windows on Body
for obj_name in ["Door_Left_1", "Door_Right_1", "Door_Rear_0"]:
    if obj_name in bpy.data.objects:
        obj = bpy.data.objects[obj_name]
        for i, m in enumerate(obj.data.materials):
            if m and m.name == "Body_Glass":
                obj.data.materials[i] = mat_privacy

if "Body" in bpy.data.objects:
    body_obj = bpy.data.objects["Body"]
    bg_idx = None
    for i, m in enumerate(body_obj.data.materials):
        if m and m.name == "Body_Glass":
            bg_idx = i
            break
    if bg_idx is not None:
        body_obj.data.materials.append(mat_privacy)
        priv_idx = len(body_obj.data.materials) - 1
        for poly in body_obj.data.polygons:
            if poly.material_index == bg_idx and poly.center.x < -0.2:
                poly.material_index = priv_idx

# Crystal Clear Headlamps & Reflectors
if "Lens_Clear" in bpy.data.materials:
    mat_lc = bpy.data.materials["Lens_Clear"]
    reset_principled(
        mat_lc,
        base_color=(0.97, 0.99, 1.0, 1.0),
        metallic=0.0,
        roughness=0.01,
        specular=0.85,
        clearcoat=1.0,
        clearcoat_roughness=0.01,
        ior=1.50,
        transmission=0.94,
        alpha=0.22
    )
    mat_lc.blend_method = 'BLEND'

if "Reflector" in bpy.data.materials:
    reset_principled(
        bpy.data.materials["Reflector"],
        base_color=(0.94, 0.95, 0.97, 1.0),
        metallic=1.0,
        roughness=0.04,
        specular=0.9
    )

if "Chrome" in bpy.data.materials:
    reset_principled(
        bpy.data.materials["Chrome"],
        base_color=(0.92, 0.93, 0.95, 1.0),
        metallic=1.0,
        roughness=0.05,
        specular=0.9
    )

if "Mirror_Glass" in bpy.data.materials:
    reset_principled(
        bpy.data.materials["Mirror_Glass"],
        base_color=(0.90, 0.92, 0.94, 1.0),
        metallic=1.0,
        roughness=0.02
    )

# Lights
if "Lamp_White" in bpy.data.materials:
    reset_principled(
        bpy.data.materials["Lamp_White"],
        base_color=(0.95, 0.97, 1.0, 1.0),
        metallic=0.1,
        roughness=0.08,
        emission=(0.98, 0.97, 0.94, 1.0),
        emission_strength=0.05
    )
if "Lamp_Amber" in bpy.data.materials:
    reset_principled(
        bpy.data.materials["Lamp_Amber"],
        base_color=(0.72, 0.24, 0.01, 1.0),
        metallic=0.25,
        roughness=0.08,
        clearcoat=1.0,
        emission=(0.0, 0.0, 0.0, 1.0),
        emission_strength=0.0
    )
if "Lamp_Red" in bpy.data.materials:
    reset_principled(
        bpy.data.materials["Lamp_Red"],
        base_color=(0.68, 0.02, 0.02, 1.0),
        metallic=0.1,
        roughness=0.10,
        clearcoat=1.0,
        emission=(0.8, 0.03, 0.02, 1.0),
        emission_strength=0.25
    )
if "Lens_Red" in bpy.data.materials:
    mat_lr = bpy.data.materials["Lens_Red"]
    reset_principled(
        mat_lr,
        base_color=(0.75, 0.02, 0.02, 1.0),
        metallic=0.0,
        roughness=0.04,
        clearcoat=1.0,
        ior=1.50,
        transmission=0.75,
        alpha=0.85
    )

# Black plastics, trims, grille, interior
for mname, col, rough, cc in [
    ("Black_Gloss", (0.018, 0.019, 0.022, 1.0), 0.12, 0.8),
    ("Black_Matte", (0.030, 0.032, 0.035, 1.0), 0.65, 0.0),
    ("Black_Plastic", (0.025, 0.027, 0.030, 1.0), 0.48, 0.0),
    ("Black_Trim", (0.022, 0.024, 0.027, 1.0), 0.42, 0.0),
    ("License_Plate_Frame", (0.018, 0.019, 0.021, 1.0), 0.35, 0.2),
    ("Interior", (0.045, 0.047, 0.052, 1.0), 0.72, 0.0),
]:
    if mname in bpy.data.materials:
        reset_principled(bpy.data.materials[mname], col, metallic=0.0, roughness=rough, clearcoat=cc)

# Silver Multi-Spoke Alloys, Brake Calipers & Matte Rubber Tires
for mname in ["Rim", "Rim_Metal"]:
    if mname in bpy.data.materials:
        reset_principled(
            bpy.data.materials[mname],
            base_color=(0.78, 0.80, 0.82, 1.0),
            metallic=0.92,
            roughness=0.16,
            clearcoat=0.6,
            clearcoat_roughness=0.05
        )
if "Rim_Black" in bpy.data.materials:
    # Make dark alloy recesses bright silver-gunmetal like OEM Toyota Wish alloys
    reset_principled(
        bpy.data.materials["Rim_Black"],
        base_color=(0.56, 0.58, 0.61, 1.0),
        metallic=0.88,
        roughness=0.22,
        clearcoat=0.4
    )
if "Wheel_Badge" in bpy.data.materials:
    reset_principled(
        bpy.data.materials["Wheel_Badge"],
        base_color=(0.68, 0.70, 0.73, 1.0),
        metallic=0.90,
        roughness=0.14,
        clearcoat=0.8
    )
if "Brake_Caliper" in bpy.data.materials:
    reset_principled(
        bpy.data.materials["Brake_Caliper"],
        base_color=(0.36, 0.37, 0.39, 1.0),
        metallic=0.75,
        roughness=0.42
    )
if "Brake_Disc" in bpy.data.materials:
    reset_principled(
        bpy.data.materials["Brake_Disc"],
        base_color=(0.52, 0.53, 0.55, 1.0),
        metallic=0.92,
        roughness=0.32
    )
if "Tire" in bpy.data.materials:
    reset_principled(
        bpy.data.materials["Tire"],
        base_color=(0.014, 0.015, 0.017, 1.0),
        metallic=0.0,
        roughness=0.80,
        specular=0.18
    )

# 5. Build 3D Sculpted Toyota Oval Emblem & Crisp Chrome Grille Accents
chrome_mat = bpy.data.materials.get("Chrome") or bpy.data.materials.new("Chrome")
gloss_blk_mat = bpy.data.materials.get("Black_Gloss") or bpy.data.materials.new("Black_Gloss")

def create_oval_ring(name, rx, ry, tube_r, mat, segs=36, tube_segs=12):
    bm = bmesh.new()
    rings = []
    for i in range(segs):
        theta = 2.0 * math.pi * i / segs
        cx = 0.0
        cy = rx * math.cos(theta)
        cz = ry * math.sin(theta)
        # Tangent in YZ plane
        ty = -rx * math.sin(theta)
        tz = ry * math.cos(theta)
        tlen = math.hypot(ty, tz)
        # Normal in YZ plane (outward)
        ny = tz / tlen
        nz = -ty / tlen
        ring = []
        for j in range(tube_segs):
            phi = 2.0 * math.pi * j / tube_segs
            vx = cx + tube_r * math.cos(phi)
            vy = cy + tube_r * math.sin(phi) * ny
            vz = cz + tube_r * math.sin(phi) * nz
            ring.append(bm.verts.new((vx, vy, vz)))
        rings.append(ring)
    for i in range(segs):
        r0 = rings[i]
        r1 = rings[(i + 1) % segs]
        for j in range(tube_segs):
            j1 = (j + 1) % tube_segs
            bm.faces.new((r0[j], r1[j], r1[j1], r0[j1]))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj

def create_toyota_badge(prefix, loc, rot_y_deg, scale=1.0, facing=1.0):
    objs = []
    # Outer oval ring
    o1 = create_oval_ring(f"{prefix}_Outer", 0.058 * scale, 0.038 * scale, 0.0055 * scale, chrome_mat)
    # Inner vertical oval
    o2 = create_oval_ring(f"{prefix}_InnerV", 0.019 * scale, 0.036 * scale, 0.0045 * scale, chrome_mat)
    # Inner horizontal upper oval
    o3 = create_oval_ring(f"{prefix}_InnerH", 0.044 * scale, 0.015 * scale, 0.0045 * scale, chrome_mat)
    for v in o3.data.vertices:
        v.co.z += 0.016 * scale
    o3.data.update()

    # Glossy black oval backing plate
    bm = bmesh.new()
    segs = 32
    front_vs = []
    back_vs = []
    for i in range(segs):
        a = 2.0 * math.pi * i / segs
        y = 0.057 * scale * math.cos(a)
        z = 0.037 * scale * math.sin(a)
        front_vs.append(bm.verts.new((-0.002 * facing * scale, y, z)))
        back_vs.append(bm.verts.new((-0.012 * facing * scale, y, z)))
    bm.faces.new(front_vs if facing > 0 else list(reversed(front_vs)))
    bm.faces.new(list(reversed(back_vs)) if facing > 0 else back_vs)
    for i in range(segs):
        i1 = (i + 1) % segs
        bm.faces.new((front_vs[i], back_vs[i], back_vs[i1], front_vs[i1]))
    mesh_bg = bpy.data.meshes.new(f"{prefix}_Backing")
    bm.to_mesh(mesh_bg)
    bm.free()
    obg = bpy.data.objects.new(f"{prefix}_Backing", mesh_bg)
    obg.data.materials.append(gloss_blk_mat)
    bpy.context.collection.objects.link(obg)

    for o in [o1, o2, o3, obg]:
        o.location = loc
        o.rotation_euler = (0.0, math.radians(rot_y_deg), 0.0)
        objs.append(o)
    return objs

# Front grille Toyota badge (mounted cleanly at center of front grille)
front_badge_x = 2.318 * SX
front_badge_z = 0.605 * SZ
create_toyota_badge("Toyota_Badge_Front", (front_badge_x, 0.0, front_badge_z), rot_y_deg=-10.0, scale=1.15, facing=1.0)

# Crisp horizontal chrome grille accent bars (curved gently to match front nose)
def create_chrome_grille_bar(name, x_center, half_y, z_pos, height, depth, curve_back=0.055):
    bm = bmesh.new()
    steps = 16
    rings = []
    for i in range(steps + 1):
        t = -1.0 + 2.0 * i / steps
        y = t * half_y
        x = x_center - curve_back * (t * t)
        v0 = bm.verts.new((x, y, z_pos - height * 0.5))
        v1 = bm.verts.new((x, y, z_pos + height * 0.5))
        v2 = bm.verts.new((x - depth, y, z_pos + height * 0.5))
        v3 = bm.verts.new((x - depth, y, z_pos - height * 0.5))
        rings.append((v0, v1, v2, v3))
    for i in range(steps):
        r0, r1 = rings[i], rings[i + 1]
        for k in range(4):
            k1 = (k + 1) % 4
            bm.faces.new((r0[k], r1[k], r1[k1], r0[k1]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(chrome_mat)
    bpy.context.collection.objects.link(obj)
    return obj

def create_grille_slat(name, x_center, half_y, z_pos, height, depth, curve_back, mat):
    obj = create_chrome_grille_bar(name, x_center, half_y, z_pos, height, depth, curve_back=curve_back)
    obj.data.materials[0] = mat
    return obj

# Solid glossy black horizontal louver backing to mask underlying diagonal bar cleanly
create_grille_slat("Grille_Backing_Slat", 2.298 * SX, 0.355 * SY, 0.595 * SZ, 0.145, 0.025, 0.062, gloss_blk_mat)
# Crisp Toyota Wish chrome accent bars
create_chrome_grille_bar("Grille_Chrome_Top", 2.310 * SX, 0.370 * SY, 0.662 * SZ, 0.018, 0.024, curve_back=0.065)
create_chrome_grille_bar("Grille_Chrome_Mid", 2.316 * SX, 0.350 * SY, 0.605 * SZ, 0.014, 0.024, curve_back=0.060)
create_chrome_grille_bar("Grille_Chrome_Bot", 2.312 * SX, 0.320 * SY, 0.548 * SZ, 0.012, 0.022, curve_back=0.056)

# Rear Toyota badge & signature Toyota Wish chrome tailgate garnish bar
rear_badge_x = -2.238 * SX
rear_badge_z = 0.985 * SZ
create_toyota_badge("Toyota_Badge_Rear", (rear_badge_x, 0.0, rear_badge_z), rot_y_deg=8.0, scale=0.92, facing=-1.0)
create_chrome_grille_bar("Rear_Chrome_Garnish", -2.210 * SX, 0.30 * SY, 0.935 * SZ, 0.022, -0.018, curve_back=-0.015)

# 6. Build Authentic Zimbabwe License Plates "AEG 4812" (White Front, Yellow Rear)
def create_plate_material(name, img_path):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (400, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (100, 0)
    bsdf.inputs["Metallic"].default_value = 0.08
    bsdf.inputs["Roughness"].default_value = 0.24
    if "Clearcoat" in bsdf.inputs:
        bsdf.inputs["Clearcoat"].default_value = 0.65
        bsdf.inputs["Clearcoat Roughness"].default_value = 0.08

    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.location = (-250, 0)
    img = bpy.data.images.load(img_path)
    img.pack()
    tex.image = img

    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat

def create_license_plate(name, x_face, y_min, y_max, z_min, z_max, thickness, facing, mat):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Front face at x_face, back face shifted inward by thickness
    xb = x_face - facing * thickness
    if facing > 0:
        # Front plate facing +X: viewer left is y_min (u=0), viewer right is y_max (u=1)
        f0 = bm.verts.new((x_face, y_min, z_min))
        f1 = bm.verts.new((x_face, y_max, z_min))
        f2 = bm.verts.new((x_face, y_max, z_max))
        f3 = bm.verts.new((x_face, y_min, z_max))
        b0 = bm.verts.new((xb, y_min, z_min))
        b1 = bm.verts.new((xb, y_max, z_min))
        b2 = bm.verts.new((xb, y_max, z_max))
        b3 = bm.verts.new((xb, y_min, z_max))
        front_face = bm.faces.new((f0, f1, f2, f3))
        uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    else:
        # Rear plate facing -X: viewer left is y_max (u=0), viewer right is y_min (u=1)
        f0 = bm.verts.new((x_face, y_max, z_min))
        f1 = bm.verts.new((x_face, y_min, z_min))
        f2 = bm.verts.new((x_face, y_min, z_max))
        f3 = bm.verts.new((x_face, y_max, z_max))
        b0 = bm.verts.new((xb, y_max, z_min))
        b1 = bm.verts.new((xb, y_min, z_min))
        b2 = bm.verts.new((xb, y_min, z_max))
        b3 = bm.verts.new((xb, y_max, z_max))
        front_face = bm.faces.new((f0, f1, f2, f3))
        uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]

    for loop, uv in zip(front_face.loops, uvs):
        loop[uv_layer].uv = uv

    # Back and sides
    bm.faces.new((b3, b2, b1, b0))
    bm.faces.new((f0, b0, b1, f1))
    bm.faces.new((f1, b1, b2, f2))
    bm.faces.new((f2, b2, b3, f3))
    bm.faces.new((f3, b3, b0, f0))

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj

mat_plate_front = create_plate_material("Zim_Plate_Front_AEG4812", FRONT_PLATE_IMG)
mat_plate_rear = create_plate_material("Zim_Plate_Rear_AEG4812", REAR_PLATE_IMG)

# Exact scaled plate recess coordinates from License_Plate_0 & License_Plate_1
create_license_plate(
    "Zimbabwe_Plate_Front_AEG4812",
    x_face=2.3395 * SX,
    y_min=-0.258 * SY,
    y_max=0.258 * SY,
    z_min=0.374 * SZ - min_wheel_z,
    z_max=0.486 * SZ - min_wheel_z,
    thickness=0.008,
    facing=1.0,
    mat=mat_plate_front
)

create_license_plate(
    "Zimbabwe_Plate_Rear_AEG4812",
    x_face=-2.192 * SX,
    y_min=-0.258 * SY,
    y_max=0.258 * SY,
    z_min=0.794 * SZ - min_wheel_z,
    z_max=0.906 * SZ - min_wheel_z,
    thickness=0.008,
    facing=-1.0,
    mat=mat_plate_rear
)

# Apply transforms on all newly created meshes so everything is cleanly in world space
bpy.context.view_layer.update()
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.data.objects:
    if o.type == 'MESH':
        o.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.context.view_layer.update()

# Verify final vehicle dimensions & ground contact
car_objs = [o for o in bpy.data.objects if o.type == 'MESH']
bmin = [1e9, 1e9, 1e9]
bmax = [-1e9, -1e9, -1e9]
for o in car_objs:
    mn, mx = get_world_bbox(o)
    for i in range(3):
        bmin[i] = min(bmin[i], mn[i])
        bmax[i] = max(bmax[i], mx[i])
print(f"FINAL VEHICLE BOUNDS: X=[{bmin[0]:.3f}, {bmax[0]:.3f}] (L={bmax[0]-bmin[0]:.3f}m), "
      f"Y=[{bmin[1]:.3f}, {bmax[1]:.3f}] (W={bmax[1]-bmin[1]:.3f}m), "
      f"Z=[{bmin[2]:.4f}, {bmax[2]:.3f}] (H={bmax[2]-bmin[2]:.3f}m)")

# 7. Export final GLB (vehicle objects ONLY, with packed textures)
bpy.ops.object.select_all(action='DESELECT')
for o in car_objs:
    o.select_set(True)

bpy.ops.export_scene.gltf(
    filepath=OUT_GLB,
    export_format='GLB',
    use_selection=True,
    export_materials='EXPORT',
    export_texcoords=True,
    export_normals=True,
    export_apply=True
)
print("Exported GLB to:", OUT_GLB)

# 8. Build Photorealistic Harare Asphalt Road & Nishita Sky Cycles Scene
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 64
try:
    scene.cycles.use_denoising = True
    scene.cycles.denoiser = 'OPENIMAGEDENOISE'
except Exception as e:
    print("Denoiser note:", e)
    scene.cycles.use_denoising = False
scene.cycles.max_bounces = 6
scene.cycles.use_adaptive_sampling = True
scene.cycles.adaptive_threshold = 0.02
scene.cycles.diffuse_bounces = 4
scene.cycles.glossy_bounces = 4
scene.cycles.transmission_bounces = 8
scene.cycles.transparent_max_bounces = 8

scene.render.resolution_x = 1600
scene.render.resolution_y = 900
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.filepath = OUT_PNG

scene.view_settings.view_transform = 'Filmic'
scene.view_settings.look = 'Medium High Contrast'
scene.view_settings.exposure = -1.65

# World: Nishita Sky Texture (sun_elevation=32 deg, Harare altitude=1483m)
world = bpy.data.worlds.new("Harare_Nishita_World")
scene.world = world
world.use_nodes = True
wnt = world.node_tree
wnt.nodes.clear()
w_out = wnt.nodes.new("ShaderNodeOutputWorld")
w_out.location = (400, 0)
bg = wnt.nodes.new("ShaderNodeBackground")
bg.location = (150, 0)
bg.inputs["Strength"].default_value = 0.28
sky = wnt.nodes.new("ShaderNodeTexSky")
sky.location = (-200, 0)
sky.sky_type = 'NISHITA'
sky.sun_disc = True
sky.sun_size = math.radians(0.65)
sky.sun_intensity = 1.0
sky.sun_elevation = math.radians(32.0)
# Angle sun to light front-right 3/4 side cleanly and cast dramatic shadow behind/left
sky.sun_rotation = math.radians(125.0)
sky.altitude = 1483.0
sky.air_density = 1.05
sky.dust_density = 1.25  # Warm African highveld atmosphere
sky.ozone_density = 1.0
wnt.links.new(sky.outputs["Color"], bg.inputs["Color"])
wnt.links.new(bg.outputs["Background"], w_out.inputs["Surface"])

# Realistic Harare Asphalt Road Ground Plane (Z=0.0)
bpy.ops.mesh.primitive_plane_add(size=120.0, location=(0.0, 0.0, 0.0))
road = bpy.context.active_object
road.name = "Harare_Asphalt_Road"
mat_road = bpy.data.materials.new("Harare_Asphalt")
mat_road.use_nodes = True
rnt = mat_road.node_tree
rnt.nodes.clear()
r_out = rnt.nodes.new("ShaderNodeOutputMaterial")
r_out.location = (650, 0)
r_bsdf = rnt.nodes.new("ShaderNodeBsdfPrincipled")
r_bsdf.location = (350, 0)
r_bsdf.inputs["Specular"].default_value = 0.35

tc = rnt.nodes.new("ShaderNodeTexCoord")
tc.location = (-900, 0)

# Fine aggregate grain
noise_fine = rnt.nodes.new("ShaderNodeTexNoise")
noise_fine.location = (-600, 200)
noise_fine.inputs["Scale"].default_value = 180.0
noise_fine.inputs["Detail"].default_value = 10.0
noise_fine.inputs["Roughness"].default_value = 0.72
rnt.links.new(tc.outputs["Object"], noise_fine.inputs["Vector"])

# Medium asphalt patch variation & Harare sun-weathered tonal variation
noise_med = rnt.nodes.new("ShaderNodeTexNoise")
noise_med.location = (-600, -50)
noise_med.inputs["Scale"].default_value = 12.0
noise_med.inputs["Detail"].default_value = 6.0
noise_med.inputs["Roughness"].default_value = 0.6
rnt.links.new(tc.outputs["Object"], noise_med.inputs["Vector"])

# Mix fine + medium for rich asphalt color
mix_fac = rnt.nodes.new("ShaderNodeMixRGB")
mix_fac.location = (-350, 120)
mix_fac.inputs["Fac"].default_value = 0.45
rnt.links.new(noise_fine.outputs["Fac"], mix_fac.inputs["Color1"])
rnt.links.new(noise_med.outputs["Fac"], mix_fac.inputs["Color2"])

ramp_col = rnt.nodes.new("ShaderNodeValToRGB")
ramp_col.location = (-120, 180)
ramp_col.color_ramp.elements[0].position = 0.25
ramp_col.color_ramp.elements[0].color = (0.032, 0.032, 0.035, 1.0)
ramp_col.color_ramp.elements[1].position = 0.78
ramp_col.color_ramp.elements[1].color = (0.082, 0.080, 0.078, 1.0)
rnt.links.new(mix_fac.outputs["Color"], ramp_col.inputs["Fac"])

# Roughness variation (weathered asphalt 0.65 - 0.88)
ramp_rough = rnt.nodes.new("ShaderNodeValToRGB")
ramp_rough.location = (-120, -40)
ramp_rough.color_ramp.elements[0].position = 0.25
ramp_rough.color_ramp.elements[0].color = (0.62, 0.62, 0.62, 1.0)
ramp_rough.color_ramp.elements[1].position = 0.80
ramp_rough.color_ramp.elements[1].color = (0.88, 0.88, 0.88, 1.0)
rnt.links.new(noise_med.outputs["Fac"], ramp_rough.inputs["Fac"])

# Asphalt micro-bump
bump_road = rnt.nodes.new("ShaderNodeBump")
bump_road.location = (80, -220)
bump_road.inputs["Strength"].default_value = 0.18
bump_road.inputs["Distance"].default_value = 0.008
rnt.links.new(noise_fine.outputs["Fac"], bump_road.inputs["Height"])

rnt.links.new(ramp_col.outputs["Color"], r_bsdf.inputs["Base Color"])
rnt.links.new(ramp_rough.outputs["Color"], r_bsdf.inputs["Roughness"])
rnt.links.new(bump_road.outputs["Normal"], r_bsdf.inputs["Normal"])
rnt.links.new(r_bsdf.outputs["BSDF"], r_out.inputs["Surface"])
road.data.materials.append(mat_road)

# Add subtle painted white road edge line & yellow Harare road curb stripe in background for realism
def add_road_stripe(name, loc, scale, color):
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=loc)
    st = bpy.context.active_object
    st.name = name
    st.scale = scale
    m = bpy.data.materials.new(name + "_Mat")
    reset_principled(m, color, metallic=0.0, roughness=0.82)
    st.data.materials.append(m)

add_road_stripe("Harare_Road_Edge_Line", (0.0, -3.2, 0.0015), (90.0, 0.14, 1.0), (0.65, 0.64, 0.60, 1.0))
add_road_stripe("Harare_Road_Center_Line", (0.0, 2.4, 0.0015), (90.0, 0.12, 1.0), (0.72, 0.56, 0.10, 1.0))

# 9. Hero Front-3/4 Automotive Camera (52mm lens, clean framing showing front plate, grille, Toyota badge, silver paint, alloys, smoked rear glass)
cam_data = bpy.data.cameras.new("Hero_Camera")
cam_data.lens = 52.0
cam_data.sensor_width = 36.0
cam_data.clip_start = 0.1
cam_data.clip_end = 500.0
cam_obj = bpy.data.objects.new("Hero_Camera", cam_data)
bpy.context.collection.objects.link(cam_obj)
scene.camera = cam_obj

# Camera at front-right 3/4 (+X, -Y) slightly elevated (automotive eye height ~1.22m)
cam_pos = mathutils.Vector((5.45, -3.65, 1.30))
target = mathutils.Vector((0.08, 0.0, 0.72))
cam_obj.location = cam_pos
direction = target - cam_pos
cam_obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()

print("Starting Cycles 1600x900 64-sample render...")
bpy.ops.render.render(write_still=True)
print("Render complete:", OUT_PNG)
