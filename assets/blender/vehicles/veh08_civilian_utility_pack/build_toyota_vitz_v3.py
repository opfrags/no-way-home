import bpy
import bmesh
import math
import mathutils
import os

INPUT_GLB = "/tmp/veh_v3/openx/extracted/vehicles/generic_hatchback_2011/generic_hatchback_2011.glb"
FRONT_PLATE_IMG = "/tmp/veh_v3/toyota_vitz/plate_front_AFK3194.png"
REAR_PLATE_IMG = "/tmp/veh_v3/toyota_vitz/plate_rear_AFK3194.png"
OUTPUT_GLB = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3/veh08_toyota_vitz.glb"
OUTPUT_PREVIEW = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3/preview_veh08_toyota_vitz_v3.png"

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=INPUT_GLB)

# -------------------------------------------------------------------------
# 1. Helper to get/set Principled BSDF cleanly
# -------------------------------------------------------------------------
def reset_principled(mat, base_color, metallic=0.0, roughness=0.5, specular=0.5,
                     clearcoat=0.0, clearcoat_roughness=0.03, ior=1.45,
                     transmission=0.0, alpha=1.0, emission=None, emission_strength=0.0):
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (300, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (0, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular" in bsdf.inputs:
        bsdf.inputs["Specular"].default_value = specular
    if "Clearcoat" in bsdf.inputs:
        bsdf.inputs["Clearcoat"].default_value = clearcoat
    if "Clearcoat Roughness" in bsdf.inputs:
        bsdf.inputs["Clearcoat Roughness"].default_value = clearcoat_roughness
    if "IOR" in bsdf.inputs:
        bsdf.inputs["IOR"].default_value = ior
    if "Transmission" in bsdf.inputs:
        bsdf.inputs["Transmission"].default_value = transmission
    if "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = alpha
    if emission is not None and "Emission" in bsdf.inputs:
        bsdf.inputs["Emission"].default_value = emission
    if "Emission Strength" in bsdf.inputs:
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    if alpha < 0.99:
        mat.blend_method = 'BLEND'
    else:
        mat.blend_method = 'OPAQUE'
    return bsdf

# -------------------------------------------------------------------------
# 2. Customize all automotive materials for Toyota Vitz Silver Mica Metallic
# -------------------------------------------------------------------------
mats = bpy.data.materials

if "Body" in mats:
    # Bright Silver Mica Metallic automotive clearcoat car paint
    reset_principled(
        mats["Body"],
        base_color=(0.56, 0.59, 0.63, 1.0),
        metallic=0.82,
        roughness=0.19,
        specular=0.65,
        clearcoat=1.0,
        clearcoat_roughness=0.03,
        ior=1.50,
    )

if "Black_Plastic" in mats:
    # Crisp black honeycomb/slat front grille & exterior trim
    reset_principled(
        mats["Black_Plastic"],
        base_color=(0.022, 0.023, 0.026, 1.0),
        metallic=0.0,
        roughness=0.32,
        specular=0.50,
        clearcoat=0.15,
        clearcoat_roughness=0.20,
    )

if "Black_Matte" in mats:
    reset_principled(
        mats["Black_Matte"],
        base_color=(0.018, 0.019, 0.021, 1.0),
        metallic=0.0,
        roughness=0.68,
        specular=0.30,
    )

if "Grey_Plastic" in mats:
    reset_principled(
        mats["Grey_Plastic"],
        base_color=(0.055, 0.058, 0.064, 1.0),
        metallic=0.05,
        roughness=0.45,
        specular=0.40,
    )

if "Chrome" in mats:
    reset_principled(
        mats["Chrome"],
        base_color=(0.95, 0.96, 0.98, 1.0),
        metallic=1.0,
        roughness=0.04,
        specular=0.9,
    )

if "Chrome_Satin" in mats:
    reset_principled(
        mats["Chrome_Satin"],
        base_color=(0.86, 0.88, 0.91, 1.0),
        metallic=0.95,
        roughness=0.14,
        specular=0.8,
    )

if "Steel" in mats:
    reset_principled(
        mats["Steel"],
        base_color=(0.68, 0.70, 0.73, 1.0),
        metallic=0.90,
        roughness=0.22,
    )

if "Steel_Wheel" in mats:
    # Silver multi-spoke alloy wheels
    reset_principled(
        mats["Steel_Wheel"],
        base_color=(0.79, 0.81, 0.84, 1.0),
        metallic=0.88,
        roughness=0.17,
        specular=0.70,
        clearcoat=0.7,
        clearcoat_roughness=0.05,
    )

if "Tire" in mats:
    # Matte vulcanized rubber tires
    reset_principled(
        mats["Tire"],
        base_color=(0.032, 0.033, 0.035, 1.0),
        metallic=0.0,
        roughness=0.80,
        specular=0.25,
    )

if "Body_Glass" in mats:
    # Dark tinted hatchback glass with crisp sky reflections
    reset_principled(
        mats["Body_Glass"],
        base_color=(0.008, 0.012, 0.016, 1.0),
        metallic=0.0,
        roughness=0.015,
        specular=0.95,
        clearcoat=1.0,
        clearcoat_roughness=0.01,
        ior=1.52,
        transmission=0.10,
        alpha=0.88,
    )

if "Mirror_Glass" in mats:
    reset_principled(
        mats["Mirror_Glass"],
        base_color=(0.94, 0.96, 0.98, 1.0),
        metallic=1.0,
        roughness=0.015,
    )

if "Lens_Clear" in mats:
    # Clear swept-back headlamp lenses
    reset_principled(
        mats["Lens_Clear"],
        base_color=(0.97, 0.985, 1.0, 1.0),
        metallic=0.0,
        roughness=0.02,
        specular=0.9,
        clearcoat=1.0,
        clearcoat_roughness=0.015,
        ior=1.52,
        transmission=0.92,
        alpha=0.26,
    )

if "Lamp_White" in mats:
    reset_principled(
        mats["Lamp_White"],
        base_color=(0.92, 0.94, 0.97, 1.0),
        metallic=0.85,
        roughness=0.07,
        clearcoat=0.8,
        clearcoat_roughness=0.03,
        emission=(0.95, 0.97, 1.0, 1.0),
        emission_strength=0.35,
    )

if "Lamp_Amber" in mats:
    reset_principled(
        mats["Lamp_Amber"],
        base_color=(0.72, 0.24, 0.01, 1.0),
        metallic=0.25,
        roughness=0.08,
        clearcoat=1.0,
        clearcoat_roughness=0.02,
        emission=(0.55, 0.18, 0.005, 1.0),
        emission_strength=0.05,
    )

if "Lamp_Red" in mats:
    # Glossy ruby-red rear taillight clusters
    reset_principled(
        mats["Lamp_Red"],
        base_color=(0.68, 0.015, 0.015, 1.0),
        metallic=0.15,
        roughness=0.06,
        clearcoat=1.0,
        clearcoat_roughness=0.02,
        emission=(0.55, 0.01, 0.01, 1.0),
        emission_strength=0.22,
    )

# -------------------------------------------------------------------------
# 3. Clean off-center generic grille badge on Body
# -------------------------------------------------------------------------
body_obj = bpy.data.objects.get("Body")
if body_obj:
    bp_idx = [i for i, m in enumerate(body_obj.data.materials) if m and m.name == "Black_Plastic"][0]
    st_idx = [i for i, m in enumerate(body_obj.data.materials) if m and m.name == "Steel"][0]
    reassigned = 0
    for p in body_obj.data.polygons:
        if p.material_index == st_idx:
            wc = body_obj.matrix_world @ p.center
            if wc.x > 1.80 and 0.10 < wc.y < 0.35 and 0.55 < wc.z < 0.68:
                p.material_index = bp_idx
                reassigned += 1
    print(f"Cleaned {reassigned} generic off-center grille badge faces.")

# -------------------------------------------------------------------------
# 4. Build 3D Chrome Toyota Emblem (front grille + rear hatch)
# -------------------------------------------------------------------------
chrome_mat = mats.get("Chrome") or bpy.data.materials.new("Toyota_Chrome")
if chrome_mat.name == "Toyota_Chrome":
    reset_principled(chrome_mat, (0.95, 0.96, 0.98, 1.0), metallic=1.0, roughness=0.04)

badge_bg_mat = bpy.data.materials.new("Toyota_Badge_Backing")
reset_principled(badge_bg_mat, (0.015, 0.015, 0.018, 1.0), metallic=0.0, roughness=0.10, clearcoat=1.0, clearcoat_roughness=0.02)

def create_toyota_emblem(name, width=0.112, height=0.074, depth=0.010, parent=None):
    """Creates a crisp 3D Toyota 3-oval chrome emblem centered at origin, facing +X."""
    bm_chrome = bmesh.new()
    bm_back = bmesh.new()

    def add_oval_ring(bm, rx, ry, tube_r, cx=0.0, cy=0.0, cz=0.0, segs=36, tube_segs=10):
        # Oval in Y-Z plane, facing +X
        ring_verts = []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            py = cy + rx * math.cos(a)
            pz = cz + ry * math.sin(a)
            # Tangent in Y-Z
            ty = -rx * math.sin(a)
            tz = ry * math.cos(a)
            tlen = math.hypot(ty, tz)
            # Outward normal in Y-Z
            ny = tz / tlen
            nz = -ty / tlen
            sec = []
            for j in range(tube_segs):
                b = 2.0 * math.pi * j / tube_segs
                vx = cx + tube_r * math.cos(b)
                vy = py + tube_r * math.sin(b) * ny
                vz = pz + tube_r * math.sin(b) * nz
                sec.append(bm.verts.new((vx, vy, vz)))
            ring_verts.append(sec)
        for i in range(segs):
            s0 = ring_verts[i]
            s1 = ring_verts[(i + 1) % segs]
            for j in range(tube_segs):
                jn = (j + 1) % tube_segs
                bm.faces.new((s0[j], s1[j], s1[jn], s0[jn]))

    rx = width * 0.5
    ry = height * 0.5
    t_outer = height * 0.075
    t_inner = height * 0.062

    # 1. Outer main oval
    add_oval_ring(bm_chrome, rx, ry, t_outer, cx=depth * 0.65)
    # 2. Inner horizontal oval (upper part of the T)
    add_oval_ring(bm_chrome, rx * 0.68, ry * 0.28, t_inner, cx=depth * 0.72, cz=ry * 0.34)
    # 3. Inner vertical oval (stem of the T)
    add_oval_ring(bm_chrome, rx * 0.24, ry * 0.82, t_inner, cx=depth * 0.70, cz=-ry * 0.02)

    # Glossy black oval backing plinth
    segs = 36
    back_front = []
    back_rear = []
    for i in range(segs):
        a = 2.0 * math.pi * i / segs
        py = (rx * 0.98) * math.cos(a)
        pz = (ry * 0.98) * math.sin(a)
        back_front.append(bm_back.verts.new((depth * 0.35, py, pz)))
        back_rear.append(bm_back.verts.new((-depth * 0.45, py, pz)))
    bm_back.faces.new(back_front)
    bm_back.faces.new(list(reversed(back_rear)))
    for i in range(segs):
        inext = (i + 1) % segs
        bm_back.faces.new((back_rear[i], back_front[i], back_front[inext], back_rear[inext]))

    bmesh.ops.recalc_face_normals(bm_chrome, faces=bm_chrome.faces)
    bmesh.ops.recalc_face_normals(bm_back, faces=bm_back.faces)

    mesh_c = bpy.data.meshes.new(name + "_ChromeMesh")
    bm_chrome.to_mesh(mesh_c)
    bm_chrome.free()
    for p in mesh_c.polygons:
        p.use_smooth = True
    obj_c = bpy.data.objects.new(name + "_Chrome", mesh_c)
    obj_c.data.materials.append(chrome_mat)
    bpy.context.scene.collection.objects.link(obj_c)

    mesh_b = bpy.data.meshes.new(name + "_BackMesh")
    bm_back.to_mesh(mesh_b)
    bm_back.free()
    obj_b = bpy.data.objects.new(name + "_Back", mesh_b)
    obj_b.data.materials.append(badge_bg_mat)
    bpy.context.scene.collection.objects.link(obj_b)

    empty = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(empty)
    obj_c.parent = empty
    obj_b.parent = empty
    if parent:
        empty.parent = parent
    return empty

# Place front Toyota emblem centered on the upper honeycomb grille
# Inspecting front grille: X~1.882 at center Y=0, Z~0.618, tilted slightly backward (~14 deg)
front_badge = create_toyota_emblem("Toyota_Badge_Front", width=0.118, height=0.078, depth=0.012)
front_badge.location = (1.884, 0.0, 0.625)
front_badge.rotation_euler = (0.0, math.radians(-14.0), 0.0)

# Place rear Toyota emblem centered on rear hatch above rear plate
rear_badge = create_toyota_emblem("Toyota_Badge_Rear", width=0.095, height=0.064, depth=0.010)
rear_badge.location = (-1.848, 0.0, 0.905)
rear_badge.rotation_euler = (0.0, math.radians(-8.0), math.radians(180.0))

# -------------------------------------------------------------------------
# 5. Replace Front & Rear License Plates with Authentic Zimbabwe "AFK 3194"
# -------------------------------------------------------------------------
def make_plate_material(name, image_path):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (400, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (100, 0)
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.location = (-250, 0)
    img = bpy.data.images.load(image_path)
    img.pack()
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    bsdf.inputs["Metallic"].default_value = 0.08
    bsdf.inputs["Roughness"].default_value = 0.24
    if "Clearcoat" in bsdf.inputs:
        bsdf.inputs["Clearcoat"].default_value = 0.6
        bsdf.inputs["Clearcoat Roughness"].default_value = 0.08
    return mat

front_plate_mat = make_plate_material("ZW_Plate_Front_AFK3194", FRONT_PLATE_IMG)
rear_plate_mat = make_plate_material("ZW_Plate_Rear_AFK3194", REAR_PLATE_IMG)
plate_frame_mat = mats.get("Black_Plastic")

def create_zim_plate_mesh(name, width, height, thickness, face_mat, facing_positive_x=True):
    """Creates a clean flush-mounted license plate centered at origin.
    If facing_positive_x=True, front face normal is +X and reads left-to-right when viewed from +X (so left is +Y, right is -Y).
    If facing_positive_x=False, front face normal is -X and reads left-to-right when viewed from -X (so left is -Y, right is +Y).
    """
    hw = width * 0.5
    hh = height * 0.5
    ht = thickness * 0.5

    bm = bmesh.new()
    # Create a box
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= thickness
        v.co.y *= width
        v.co.z *= height

    uv_layer = bm.loops.layers.uv.new("UVMap")
    mesh = bpy.data.meshes.new(name + "_Mesh")
    mesh.materials.append(plate_frame_mat)  # idx 0: dark backing/edges
    mesh.materials.append(face_mat)         # idx 1: textured front face

    for f in bm.faces:
        n = f.normal
        is_front = (n.x > 0.5) if facing_positive_x else (n.x < -0.5)
        if is_front:
            f.material_index = 1
            for loop in f.loops:
                co = loop.vert.co
                # When looking from +X toward origin, +Y is to the viewer's LEFT, -Y is to the viewer's RIGHT.
                # Wait: in right-handed Z-up: viewer at +X looking toward -X has +Z up, and cross(forward=-X, up=+Z) = +Y!
                # Wait: cross((-1,0,0), (0,0,1)) = (0, 1, 0) = +Y is viewer's RIGHT!
                # Let's double check!
                # Stand at (5, 0, 0), face (-1, 0, 0), head at +Z.
                # Your right hand points toward +Y! Your left hand points toward -Y!
                # YES! (-1,0,0) x (0,0,1) = (0*1 - 0*0, 0*0 - (-1)*1, (-1)*0 - 0*0) = (0, +1, 0) = RIGHT!
                # Therefore, when facing +X (viewer at +X looking at plate):
                #   viewer's LEFT  = -Y -> u = 0.0
                #   viewer's RIGHT = +Y -> u = 1.0
                # When facing -X (viewer at -X looking toward +X):
                #   viewer's LEFT  = +Y -> u = 0.0
                #   viewer's RIGHT = -Y -> u = 1.0
                if facing_positive_x:
                    u = (co.y + hw) / width
                else:
                    u = (hw - co.y) / width
                v = (co.z + hh) / height
                loop[uv_layer].uv = (u, v)
        else:
            f.material_index = 0
            for loop in f.loops:
                loop[uv_layer].uv = (0.0, 0.0)

    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj

# Remove old VEVALABS license plate meshes
for old_lp in ["License_Plate_0", "License_Plate_1"]:
    o = bpy.data.objects.get(old_lp)
    if o:
        bpy.data.objects.remove(o, do_unlink=True)

# Mount new front plate (exact location and -10.0 deg tilt of License_Plate_0)
# Normal of old front plate was (0.9848, 0, -0.1736), which is a rotation around Y by +10 deg!
# Let's verify: rotating +X=(1,0,0) around Y by +theta gives (cos(theta), 0, -sin(theta)).
# For theta = +10 deg: (0.9848, 0, -0.1736). EXACT MATCH!
front_plate = create_zim_plate_mesh("ZW_License_Plate_Front", 0.520, 0.110, 0.010, front_plate_mat, facing_positive_x=True)
front_plate.location = (1.883, 0.0, 0.409)
front_plate.rotation_euler = (0.0, math.radians(10.0), 0.0)

# Mount new rear plate (exact location and normal (-0.9962, 0, +0.0871) of License_Plate_1)
# Rotating -X=(-1,0,0) around Y by +5 deg gives (-cos(5), 0, +sin(5)) = (-0.9962, 0, +0.0871). EXACT MATCH!
rear_plate = create_zim_plate_mesh("ZW_License_Plate_Rear", 0.520, 0.110, 0.010, rear_plate_mat, facing_positive_x=False)
rear_plate.location = (-1.823, 0.0, 0.742)
rear_plate.rotation_euler = (0.0, math.radians(5.0), 0.0)

# -------------------------------------------------------------------------
# 6. Ground tires cleanly at Z = 0.0
# -------------------------------------------------------------------------
bpy.context.view_layer.update()
min_z = 1e9
for obj in bpy.data.objects:
    if obj.type == 'MESH':
        for v in obj.bound_box:
            w = obj.matrix_world @ mathutils.Vector(v)
            if w.z < min_z:
                min_z = w.z
print(f"Pre-grounding min_z = {min_z:.6f}")
if abs(min_z) > 1e-6:
    for obj in bpy.data.objects:
        if obj.parent is None:
            obj.location.z -= min_z
    bpy.context.view_layer.update()

# Verify final bounding box
min_co = mathutils.Vector((1e9, 1e9, 1e9))
max_co = mathutils.Vector((-1e9, -1e9, -1e9))
for obj in bpy.data.objects:
    if obj.type == 'MESH':
        for v in obj.bound_box:
            w = obj.matrix_world @ mathutils.Vector(v)
            for i in range(3):
                min_co[i] = min(min_co[i], w[i])
                max_co[i] = max(max_co[i], w[i])
print(f"Final Vehicle BBox: min={tuple(round(x,4) for x in min_co)} max={tuple(round(x,4) for x in max_co)}")

# -------------------------------------------------------------------------
# 7. Export final GLB (vehicle only — no ground/camera/lights!)
# -------------------------------------------------------------------------
os.makedirs(os.path.dirname(OUTPUT_GLB), exist_ok=True)
bpy.ops.export_scene.gltf(
    filepath=OUTPUT_GLB,
    export_format='GLB',
    export_texcoords=True,
    export_normals=True,
    export_materials='EXPORT',
    export_image_format='AUTO',
)
print("Exported GLB to:", OUTPUT_GLB, "size:", os.path.getsize(OUTPUT_GLB), "bytes")

# -------------------------------------------------------------------------
# 8. Build Photorealistic Harare Asphalt Ground Plane & Cycles Studio Scene
# -------------------------------------------------------------------------
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 64
scene.cycles.use_adaptive_sampling = True
scene.cycles.adaptive_threshold = 0.015
scene.cycles.sample_clamp_indirect = 10.0
scene.cycles.max_bounces = 4
scene.cycles.diffuse_bounces = 2
scene.cycles.glossy_bounces = 4
scene.cycles.transmission_bounces = 4

# Enable denoising when supported by this Blender build
denoiser_items = [item.identifier for item in scene.cycles.bl_rna.properties['denoiser'].enum_items]
if 'OPENIMAGEDENOISE' in denoiser_items:
    scene.cycles.use_denoising = True
    scene.cycles.denoiser = 'OPENIMAGEDENOISE'
else:
    scene.cycles.use_denoising = False
    print("Note: OPENIMAGEDENOISE not compiled in this Blender build; rendering clean 64-sample Cycles.")

scene.render.resolution_x = 1600
scene.render.resolution_y = 900
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'

# Filmic Medium High Contrast
scene.view_settings.view_transform = 'Filmic'
scene.view_settings.look = 'Medium High Contrast'
scene.view_settings.exposure = -2.2

# Nishita Sky Texture (sun_elevation = 32 deg, Harare altitude ~1483m)
world = bpy.data.worlds.new("Harare_Nishita_World")
scene.world = world
world.use_nodes = True
wnt = world.node_tree
wnt.nodes.clear()
w_out = wnt.nodes.new("ShaderNodeOutputWorld")
w_out.location = (400, 0)
w_bg = wnt.nodes.new("ShaderNodeBackground")
w_bg.location = (150, 0)
w_bg.inputs["Strength"].default_value = 0.16
w_sky = wnt.nodes.new("ShaderNodeTexSky")
w_sky.location = (-200, 0)
w_sky.sky_type = 'NISHITA'
w_sky.sun_disc = True
w_sky.sun_size = math.radians(0.65)
w_sky.sun_intensity = 1.0
w_sky.sun_elevation = math.radians(32.0)
# Place sun to illuminate front-right 3/4 cleanly with crisp highlights & cast shadow behind-left
w_sky.sun_rotation = math.radians(125.0)
w_sky.altitude = 1483.0  # Harare elevation in meters
w_sky.air_density = 1.1
w_sky.dust_density = 1.35
w_sky.ozone_density = 1.0
wnt.links.new(w_sky.outputs["Color"], w_bg.inputs["Color"])
wnt.links.new(w_bg.outputs["Background"], w_out.inputs["Surface"])

# Realistic Harare asphalt road ground plane at Z = 0.0
bpy.ops.mesh.primitive_plane_add(size=120.0, location=(0.0, 0.0, 0.0))
ground = bpy.context.active_object
ground.name = "Harare_Asphalt_Road"

asphalt_mat = bpy.data.materials.new("Harare_Asphalt")
asphalt_mat.use_nodes = True
ant = asphalt_mat.node_tree
ant.nodes.clear()

a_out = ant.nodes.new("ShaderNodeOutputMaterial")
a_out.location = (800, 0)
a_bsdf = ant.nodes.new("ShaderNodeBsdfPrincipled")
a_bsdf.location = (480, 0)
ant.links.new(a_bsdf.outputs["BSDF"], a_out.inputs["Surface"])

tex_coord = ant.nodes.new("ShaderNodeTexCoord")
tex_coord.location = (-750, 0)

# Coarse weathering variation (tire tracks / sun-bleached Harare tarmac)
noise_macro = ant.nodes.new("ShaderNodeTexNoise")
noise_macro.location = (-480, 220)
noise_macro.inputs["Scale"].default_value = 3.5
noise_macro.inputs["Detail"].default_value = 6.0
noise_macro.inputs["Roughness"].default_value = 0.65
ant.links.new(tex_coord.outputs["Object"], noise_macro.inputs["Vector"])

# Fine aggregate gravel grain
noise_fine = ant.nodes.new("ShaderNodeTexNoise")
noise_fine.location = (-480, -40)
noise_fine.inputs["Scale"].default_value = 220.0
noise_fine.inputs["Detail"].default_value = 10.0
noise_fine.inputs["Roughness"].default_value = 0.72
ant.links.new(tex_coord.outputs["Object"], noise_fine.inputs["Vector"])

# Mix macro + fine for rich dark grey asphalt color
mix_val = ant.nodes.new("ShaderNodeMixRGB")
mix_val.location = (-200, 140)
mix_val.blend_type = 'MIX'
mix_val.inputs["Fac"].default_value = 0.45
ant.links.new(noise_macro.outputs["Fac"], mix_val.inputs["Color1"])
ant.links.new(noise_fine.outputs["Fac"], mix_val.inputs["Color2"])

ramp_col = ant.nodes.new("ShaderNodeValToRGB")
ramp_col.location = (40, 180)
ramp_col.color_ramp.elements[0].position = 0.25
ramp_col.color_ramp.elements[0].color = (0.042, 0.043, 0.046, 1.0)
ramp_col.color_ramp.elements[1].position = 0.78
ramp_col.color_ramp.elements[1].color = (0.115, 0.112, 0.108, 1.0)  # subtle warm Harare dust tint
ant.links.new(mix_val.outputs["Color"], ramp_col.inputs["Fac"])
ant.links.new(ramp_col.outputs["Color"], a_bsdf.inputs["Base Color"])

# Roughness variation (tar sheen vs dry dusty aggregate)
ramp_rough = ant.nodes.new("ShaderNodeValToRGB")
ramp_rough.location = (40, -60)
ramp_rough.color_ramp.elements[0].position = 0.25
ramp_rough.color_ramp.elements[0].color = (0.58, 0.58, 0.58, 1.0)
ramp_rough.color_ramp.elements[1].position = 0.75
ramp_rough.color_ramp.elements[1].color = (0.88, 0.88, 0.88, 1.0)
ant.links.new(noise_macro.outputs["Fac"], ramp_rough.inputs["Fac"])
ant.links.new(ramp_rough.outputs["Color"], a_bsdf.inputs["Roughness"])

# Crisp micro-bump for asphalt aggregate
bump = ant.nodes.new("ShaderNodeBump")
bump.location = (220, -240)
bump.inputs["Strength"].default_value = 0.22
bump.inputs["Distance"].default_value = 0.008
ant.links.new(noise_fine.outputs["Fac"], bump.inputs["Height"])
ant.links.new(bump.outputs["Normal"], a_bsdf.inputs["Normal"])

a_bsdf.inputs["Specular"].default_value = 0.35
ground.data.materials.append(asphalt_mat)

# Add subtle painted white Harare road edge line off to the side for scale & realism
bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0.0, -2.55, 0.002))
stripe = bpy.context.active_object
stripe.scale = (40.0, 0.12, 1.0)
stripe_mat = bpy.data.materials.new("Road_Line_White")
reset_principled(stripe_mat, (0.68, 0.67, 0.63, 1.0), metallic=0.0, roughness=0.82)
stripe.data.materials.append(stripe_mat)

# -------------------------------------------------------------------------
# 9. Hero Front-3/4 Camera Framing (1600x900)
# -------------------------------------------------------------------------
center = (min_co + max_co) * 0.5
target = mathutils.Vector((center.x + 0.08, center.y - 0.02, center.z - 0.08))

cam_data = bpy.data.cameras.new("Hero_Cam")
cam_data.lens = 54.0  # Classic automotive hero lens
cam_data.sensor_width = 36.0
cam_data.dof.use_dof = False
cam_obj = bpy.data.objects.new("Hero_Cam", cam_data)
scene.collection.objects.link(cam_obj)

# Position at front-left/right 3/4 (+X is front, -Y is passenger/right side)
# Let's place camera at (+4.65, -3.15, 1.28) for a clean, heroic front-3/4 angle
# that shows the full side profile, front grille + chrome Toyota badge, AND crisp front plate AFK 3194!
cam_obj.location = (5.45, -3.65, 1.38)
direction = target - cam_obj.location
cam_obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
scene.camera = cam_obj

scene.render.filepath = OUTPUT_PREVIEW
bpy.ops.render.render(write_still=True)
print("Rendered hero preview to:", OUTPUT_PREVIEW)
