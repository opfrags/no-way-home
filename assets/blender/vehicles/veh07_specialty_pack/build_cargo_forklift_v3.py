import bpy
import bmesh
import math
import mathutils
import os

UNCOMPRESSED_GLB = "/tmp/veh_v3/cargo_forklift/openflow_forklift_uncompressed.glb"
OUT_GLB = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3/veh07_cargo_forklift.glb"
OUT_PNG = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3/preview_veh07_cargo_forklift_v3.png"
SIDE_DECAL_IMG = "/tmp/veh_v3/cargo_forklift/rgm_side_decal.png"
REAR_DECAL_IMG = "/tmp/veh_v3/cargo_forklift/rgm_rear_decal.png"
CHEVRON_IMG = "/tmp/veh_v3/cargo_forklift/rgm_chevron_strip.png"

os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)

# 1. Import base forklift GLB
bpy.ops.import_scene.gltf(filepath=UNCOMPRESSED_GLB)
forklift = bpy.data.objects["forklift"]

bpy.context.view_layer.objects.active = forklift
forklift.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# Ground tires cleanly at Z = 0.0
min_z = min(v.co.z for v in forklift.data.vertices)
for v in forklift.data.vertices:
    v.co.z -= min_z
forklift.data.update()
bpy.context.view_layer.update()
print(f"Grounded forklift by dz={-min_z:.5f}, new min_z={min(v.co.z for v in forklift.data.vertices):.5f}")

# 2. Helper to build clean procedural PBR materials
def build_pbr_mat(mat, base_color, metallic=0.0, rough_min=0.3, rough_max=0.4,
                  clearcoat=0.0, clearcoat_rough=0.15, noise_scale=35.0,
                  bump_strength=0.02, bump_scale=60.0, specular=0.5,
                  emission_color=None, emission_strength=0.0):
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)

    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (250, 0)
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Specular"].default_value = specular
    bsdf.inputs["Clearcoat"].default_value = clearcoat
    bsdf.inputs["Clearcoat Roughness"].default_value = clearcoat_rough
    if emission_color is not None and emission_strength > 0.0:
        bsdf.inputs["Emission"].default_value = (*emission_color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-600, 0)

    # Roughness micro-variation
    noise_r = nt.nodes.new("ShaderNodeTexNoise")
    noise_r.location = (-350, 100)
    noise_r.inputs["Scale"].default_value = noise_scale
    noise_r.inputs["Detail"].default_value = 3.5
    noise_r.inputs["Roughness"].default_value = 0.6

    map_r = nt.nodes.new("ShaderNodeMapRange")
    map_r.location = (-100, 100)
    map_r.inputs["From Min"].default_value = 0.25
    map_r.inputs["From Max"].default_value = 0.75
    map_r.inputs["To Min"].default_value = rough_min
    map_r.inputs["To Max"].default_value = rough_max

    nt.links.new(tex_coord.outputs["Object"], noise_r.inputs["Vector"])
    nt.links.new(noise_r.outputs["Fac"], map_r.inputs["Value"])
    nt.links.new(map_r.outputs["Result"], bsdf.inputs["Roughness"])

    # Subtle micro-bump
    if bump_strength > 0.0:
        noise_b = nt.nodes.new("ShaderNodeTexNoise")
        noise_b.location = (-350, -160)
        noise_b.inputs["Scale"].default_value = bump_scale
        noise_b.inputs["Detail"].default_value = 4.0
        noise_b.inputs["Roughness"].default_value = 0.65

        bump = nt.nodes.new("ShaderNodeBump")
        bump.location = (-50, -160)
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.002

        nt.links.new(tex_coord.outputs["Object"], noise_b.inputs["Vector"])
        nt.links.new(noise_b.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat

# 3. Split counterweight polygons (x < -1.22) from 'base' into matte dark charcoal heavy steel
cw_mat = bpy.data.materials.new("counterweight_charcoal")
forklift.data.materials.append(cw_mat)
cw_mat_idx = len(forklift.data.materials) - 1
base_mat_idx = forklift.data.materials.find("base")

cw_count = 0
for poly in forklift.data.polygons:
    if poly.material_index == base_mat_idx:
        if poly.center.x < -1.26:
            poly.material_index = cw_mat_idx
            cw_count += 1
print(f"Assigned {cw_count} rear counterweight polygons to counterweight_charcoal")

# 4. Upgrade all 41 materials to industrial PBR
YELLOW_ORANGE = (0.76, 0.25, 0.004)      # Rich Caterpillar / Toyota industrial yellow-orange (linear)
CHARCOAL_STEEL = (0.022, 0.024, 0.027)   # Matte dark charcoal heavy steel
CHARCOAL_CAST = (0.018, 0.020, 0.023)    # Matte cast iron counterweight
FORK_STEEL = (0.048, 0.050, 0.055)       # Forged heavy steel forks
CHROME = (0.85, 0.87, 0.90)              # Polished hydraulic chrome
BOLT_STEEL = (0.34, 0.36, 0.39)          # Zinc-plated industrial bolts
RIM_STEEL = (0.065, 0.068, 0.072)        # Heavy industrial steel wheel rims
RUBBER_SIDE = (0.012, 0.012, 0.014)      # Vulcanized rubber sidewall
RUBBER_TREAD = (0.018, 0.017, 0.016)     # Slightly dusty vulcanized tire tread
SEAT_VINYL = (0.015, 0.015, 0.017)       # Matte industrial black vinyl seat
GRIP_BLACK = (0.020, 0.020, 0.022)       # Textured black ABS/rubber controls

charcoal_mats = {
    "frame", "roof", "fork_grills_01", "lift_grills_02",
    "metal_plates_01", "metal_plates_02", "metal_plates_03", "metal_plates_06",
    "metal_pole_01", "metal_pole_02", "metal_pole_03",
    "base_accent_01", "base_parts_01", "lights_frame",
    "steering_wheel_pole", "handle_pole_01", "handle_pole_02",
    "hydraulic01_pumps", "hydraulic02_pumps",
}
chrome_mats = {"hydraulic01_poles", "hydraulic02_poles"}
bolt_mats = {"metal_bolts", "metal_plates_01_bolts", "metal_plates_02_bolts", "wheel_bolts.F", "wheel_bolts.B"}
rim_mats = {"wheel_metal.F", "wheel_metal.B"}
rubber_side_mats = {"wheel_rubber.F", "wheel_rubber.B"}
rubber_tread_mats = {"wheel_rubberPattern.F", "wheel_rubberPattern.B"}
seat_mats = {"chair", "chair_sides"}
grip_mats = {"handle", "handle_end_01", "handle_end_02"}

for mat in forklift.data.materials:
    if not mat:
        continue
    name = mat.name
    if name == "base":
        build_pbr_mat(mat, YELLOW_ORANGE, metallic=0.10, rough_min=0.24, rough_max=0.34,
                      clearcoat=0.60, clearcoat_rough=0.14, noise_scale=28.0, bump_strength=0.015, bump_scale=90.0)
    elif name == "counterweight_charcoal":
        build_pbr_mat(mat, CHARCOAL_CAST, metallic=0.62, rough_min=0.48, rough_max=0.62,
                      clearcoat=0.05, noise_scale=30.0, bump_strength=0.035, bump_scale=110.0)
    elif name == "fork":
        build_pbr_mat(mat, FORK_STEEL, metallic=0.84, rough_min=0.34, rough_max=0.48,
                      noise_scale=22.0, bump_strength=0.025, bump_scale=70.0)
    elif name in charcoal_mats:
        build_pbr_mat(mat, CHARCOAL_STEEL, metallic=0.68, rough_min=0.42, rough_max=0.56,
                      clearcoat=0.05, noise_scale=26.0, bump_strength=0.025, bump_scale=85.0)
    elif name in chrome_mats:
        build_pbr_mat(mat, CHROME, metallic=0.98, rough_min=0.05, rough_max=0.10,
                      noise_scale=50.0, bump_strength=0.0)
    elif name in bolt_mats:
        build_pbr_mat(mat, BOLT_STEEL, metallic=0.90, rough_min=0.22, rough_max=0.32,
                      noise_scale=60.0, bump_strength=0.01)
    elif name in rim_mats:
        build_pbr_mat(mat, RIM_STEEL, metallic=0.72, rough_min=0.34, rough_max=0.46,
                      clearcoat=0.10, noise_scale=30.0, bump_strength=0.02)
    elif name in rubber_side_mats:
        build_pbr_mat(mat, RUBBER_SIDE, metallic=0.0, rough_min=0.76, rough_max=0.88,
                      specular=0.22, noise_scale=65.0, bump_strength=0.035, bump_scale=160.0)
    elif name in rubber_tread_mats:
        build_pbr_mat(mat, RUBBER_TREAD, metallic=0.0, rough_min=0.82, rough_max=0.93,
                      specular=0.18, noise_scale=55.0, bump_strength=0.045, bump_scale=140.0)
    elif name in seat_mats:
        build_pbr_mat(mat, SEAT_VINYL, metallic=0.0, rough_min=0.52, rough_max=0.64,
                      specular=0.35, noise_scale=45.0, bump_strength=0.03, bump_scale=180.0)
    elif name in grip_mats:
        build_pbr_mat(mat, GRIP_BLACK, metallic=0.0, rough_min=0.44, rough_max=0.54,
                      specular=0.35, noise_scale=50.0, bump_strength=0.02, bump_scale=140.0)
    elif name == "lights_glass":
        build_pbr_mat(mat, (0.96, 0.96, 0.92), metallic=0.0, rough_min=0.05, rough_max=0.08,
                      clearcoat=0.8, bump_strength=0.0,
                      emission_color=(1.0, 0.95, 0.85), emission_strength=3.0)

# 5. Build Amber Rotating Roof Beacon (mounted flush on ROPS roof at X=-0.92, Y=0.0, Z=2.148)
def create_roof_beacon(bx=-0.92, by=0.0, bz=2.148):
    created = []

    mat_beacon_base = bpy.data.materials.new("beacon_base_charcoal")
    build_pbr_mat(mat_beacon_base, (0.025, 0.026, 0.028), metallic=0.5, rough_min=0.42, rough_max=0.52, bump_strength=0.02)

    mat_beacon_chrome = bpy.data.materials.new("beacon_reflector_chrome")
    build_pbr_mat(mat_beacon_chrome, (0.92, 0.92, 0.94), metallic=1.0, rough_min=0.04, rough_max=0.07, bump_strength=0.0)

    mat_beacon_core = bpy.data.materials.new("beacon_led_core")
    build_pbr_mat(mat_beacon_core, (1.0, 0.55, 0.02), metallic=0.0, rough_min=0.1, rough_max=0.1,
                  bump_strength=0.0, emission_color=(1.0, 0.52, 0.02), emission_strength=22.0)

    # Emissive transmissive amber glass dome
    mat_beacon_glass = bpy.data.materials.new("beacon_amber_glass")
    mat_beacon_glass.use_nodes = True
    nt = mat_beacon_glass.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (1.0, 0.42, 0.008, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.10
    bsdf.inputs["IOR"].default_value = 1.49
    bsdf.inputs["Transmission"].default_value = 0.78
    bsdf.inputs["Clearcoat"].default_value = 0.9
    bsdf.inputs["Clearcoat Roughness"].default_value = 0.05
    bsdf.inputs["Emission"].default_value = (1.0, 0.36, 0.005, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 3.2
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # Rubber gasket & mounting flange
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.068, depth=0.016, location=(bx, by, bz + 0.006))
    flange = bpy.context.active_object
    flange.name = "beacon_flange"
    flange.data.materials.append(mat_beacon_base)
    created.append(flange)

    # Lower collar housing
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.056, depth=0.036, location=(bx, by, bz + 0.030))
    collar = bpy.context.active_object
    collar.name = "beacon_collar"
    collar.data.materials.append(mat_beacon_base)
    created.append(collar)

    # Internal rotating reflector + emissive bulb core
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.028, depth=0.065, location=(bx, by, bz + 0.082))
    reflector = bpy.context.active_object
    reflector.name = "beacon_reflector"
    reflector.data.materials.append(mat_beacon_chrome)
    created.append(reflector)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.022, location=(bx + 0.012, by, bz + 0.090))
    core = bpy.context.active_object
    core.name = "beacon_core"
    core.data.materials.append(mat_beacon_core)
    created.append(core)

    # Outer ribbed amber glass dome (cylinder + hemisphere cap)
    mesh_dome = bpy.data.meshes.new("beacon_dome_mesh")
    bm = bmesh.new()
    segs = 36
    # Profile points (radius, z_local)
    profile = [
        (0.054, 0.044),
        (0.053, 0.075),
        (0.051, 0.110),
        (0.048, 0.130),
        (0.040, 0.146),
        (0.026, 0.156),
        (0.010, 0.161),
    ]
    rings = []
    for r, zl in profile:
        ring = []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            # Subtle Fresnel ribbing on vertical glass wall
            rib = 0.0012 * math.sin(ang * 18) if 0.05 < zl < 0.13 else 0.0
            v = bm.verts.new(((r + rib) * math.cos(ang), (r + rib) * math.sin(ang), zl))
            ring.append(v)
        rings.append(ring)
    for ri in range(len(rings) - 1):
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((rings[ri][i], rings[ri][ni], rings[ri + 1][ni], rings[ri + 1][i]))
    top_v = bm.verts.new((0.0, 0.0, 0.162))
    for i in range(segs):
        ni = (i + 1) % segs
        bm.faces.new((rings[-1][i], rings[-1][ni], top_v))
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(mesh_dome)
    bm.free()

    dome = bpy.data.objects.new("beacon_dome", mesh_dome)
    dome.location = (bx, by, bz)
    bpy.context.collection.objects.link(dome)
    dome.data.materials.append(mat_beacon_glass)
    created.append(dome)

    return created

beacon_objs = create_roof_beacon()

# 6. Create Flush-Mounted Shrinkwrapped PIL Decals (ZERO floating!)
def make_decal_material(name, img_path):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.blend_method = 'BLEND'
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (400, 0)

    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (100, 0)
    bsdf.inputs["Roughness"].default_value = 0.30
    bsdf.inputs["Metallic"].default_value = 0.04
    bsdf.inputs["Clearcoat"].default_value = 0.35

    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.location = (-250, 0)
    img = bpy.data.images.load(img_path)
    img.pack()
    tex.image = img
    tex.extension = 'CLIP'

    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat

mat_side_decal = make_decal_material("rgm_side_decal_mat", SIDE_DECAL_IMG)
mat_rear_decal = make_decal_material("rgm_rear_decal_mat", REAR_DECAL_IMG)
mat_chevron_decal = make_decal_material("rgm_chevron_decal_mat", CHEVRON_IMG)

def create_flush_decal(name, center, size_u, size_v, axis, sign, mat, target_obj, offset=0.0022):
    """
    Create a subdivided plane facing outward along `axis` ('Y' or 'X') * `sign` (+1 or -1),
    with upright UV mapping, shrinkwrap-projected cleanly onto `target_obj`, then apply modifier.
    """
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    nu, nv = 12, 6
    verts_grid = []
    for iv in range(nv + 1):
        row = []
        v_frac = iv / nv
        z = center[2] + (v_frac - 0.5) * size_v
        for iu in range(nu + 1):
            u_frac = iu / nu
            # u runs left-to-right when viewed from outside
            if axis == 'Y':
                # Looking at -Y side from outside (-Y -> +Y): left is -X (rear), right is +X (front)
                # Looking at +Y side from outside (+Y -> -Y): left is +X (front), right is -X (rear)
                if sign < 0:
                    x = center[0] + (u_frac - 0.5) * size_u
                else:
                    x = center[0] - (u_frac - 0.5) * size_u
                y = center[1]
            elif axis == 'X':
                # Looking at -X rear from outside (-X -> +X): left is +Y, right is -Y
                x = center[0]
                if sign < 0:
                    y = center[1] - (u_frac - 0.5) * size_u
                else:
                    y = center[1] + (u_frac - 0.5) * size_u
            v = bm.verts.new((x, y, z))
            row.append(v)
        verts_grid.append(row)

    uv_layer = bm.loops.layers.uv.new("UVMap")
    for iv in range(nv):
        for iu in range(nu):
            v00 = verts_grid[iv][iu]
            v10 = verts_grid[iv][iu + 1]
            v11 = verts_grid[iv + 1][iu + 1]
            v01 = verts_grid[iv + 1][iu]
            f = bm.faces.new((v00, v10, v11, v01))
            f.smooth = False
            uvs = [
                (iu / nu, iv / nv),
                ((iu + 1) / nu, iv / nv),
                ((iu + 1) / nu, (iv + 1) / nv),
                (iu / nu, (iv + 1) / nv),
            ]
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)

    # Project directly onto forklift surface along normal axis
    sw = obj.modifiers.new("Shrinkwrap", "SHRINKWRAP")
    sw.wrap_method = 'PROJECT'
    sw.target = target_obj
    sw.offset = offset
    sw.use_project_x = (axis == 'X')
    sw.use_project_y = (axis == 'Y')
    sw.use_project_z = False
    sw.use_positive_direction = True
    sw.use_negative_direction = True

    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier="Shrinkwrap")

    # Verify normals face outward
    expected_n = mathutils.Vector((sign if axis == 'X' else 0.0, sign if axis == 'Y' else 0.0, 0.0))
    if obj.data.polygons and obj.data.polygons[0].normal.dot(expected_n) < 0:
        bm2 = bmesh.new()
        bm2.from_mesh(obj.data)
        bmesh.ops.reverse_faces(bm2, faces=bm2.faces)
        bm2.to_mesh(obj.data)
        bm2.free()
        obj.data.update()

    return obj

decal_objs = [
    # Right (-Y) and Left (+Y) counterweight side decals: "RGM CARGO - HARARE" + hazard chevron
    create_flush_decal("decal_side_R", (-1.51, -0.53, 0.845), 0.50, 0.21, 'Y', -1, mat_side_decal, forklift, offset=0.0022),
    create_flush_decal("decal_side_L", (-1.51,  0.53, 0.845), 0.50, 0.21, 'Y', +1, mat_side_decal, forklift, offset=0.0022),
    # Right (-Y) and Left (+Y) lower side skirt hazard chevron stripes
    create_flush_decal("decal_chevron_R", (-0.80, -0.54, 0.455), 0.58, 0.092, 'Y', -1, mat_chevron_decal, forklift, offset=0.0022),
    create_flush_decal("decal_chevron_L", (-0.80,  0.54, 0.455), 0.58, 0.092, 'Y', +1, mat_chevron_decal, forklift, offset=0.0022),
    # Rear (-X) counterweight decal: "RGM CARGO - HARARE" + hazard chevron
    create_flush_decal("decal_rear", (-1.93, 0.0, 0.80), 0.68, 0.28, 'X', -1, mat_rear_decal, forklift, offset=0.0025),
]

# Parent beacon and decals to forklift so the vehicle is one clean hierarchy
vehicle_objs = [forklift] + beacon_objs + decal_objs
for o in beacon_objs + decal_objs:
    o.parent = forklift

# Pack all images so GLB is 100% self-contained
bpy.ops.file.pack_all()

# 7. Export final GLB (ONLY vehicle objects, no ground/camera/lights)
bpy.ops.object.select_all(action='DESELECT')
for o in vehicle_objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = forklift

bpy.ops.export_scene.gltf(
    filepath=OUT_GLB,
    export_format='GLB',
    use_selection=True,
    export_apply=True,
    export_materials='EXPORT',
    export_normals=True,
    export_texcoords=True,
)
print(f"Exported final GLB to {OUT_GLB} ({os.path.getsize(OUT_GLB)/1024:.1f} KB)")

# 8. Build Realistic Airport Cargo Apron Environment for Cycles Preview Render
bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0.0, 0.0, 0.0))
apron = bpy.context.active_object
apron.name = "airport_cargo_apron"

mat_apron = bpy.data.materials.new("airport_apron_concrete")
mat_apron.use_nodes = True
nt = mat_apron.node_tree
nt.nodes.clear()

out = nt.nodes.new("ShaderNodeOutputMaterial")
out.location = (900, 0)
bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
bsdf.location = (600, 0)
bsdf.inputs["Specular"].default_value = 0.28

tc = nt.nodes.new("ShaderNodeTexCoord")
tc.location = (-900, 0)

# Concrete base noise (macro weathering + micro aggregate)
n_macro = nt.nodes.new("ShaderNodeTexNoise")
n_macro.location = (-600, 260)
n_macro.inputs["Scale"].default_value = 0.6
n_macro.inputs["Detail"].default_value = 4.0
n_macro.inputs["Roughness"].default_value = 0.65

n_micro = nt.nodes.new("ShaderNodeTexNoise")
n_micro.location = (-600, 40)
n_micro.inputs["Scale"].default_value = 18.0
n_micro.inputs["Detail"].default_value = 4.0
n_micro.inputs["Roughness"].default_value = 0.72

mix_n = nt.nodes.new("ShaderNodeMixRGB")
mix_n.location = (-360, 160)
mix_n.inputs["Fac"].default_value = 0.45

ramp_conc = nt.nodes.new("ShaderNodeValToRGB")
ramp_conc.location = (-140, 160)
ramp_conc.color_ramp.elements[0].position = 0.25
ramp_conc.color_ramp.elements[0].color = (0.065, 0.067, 0.070, 1.0)
ramp_conc.color_ramp.elements[1].position = 0.78
ramp_conc.color_ramp.elements[1].color = (0.145, 0.143, 0.138, 1.0)

# Concrete slab expansion joints using Brick texture
brick = nt.nodes.new("ShaderNodeTexBrick")
brick.location = (-600, -200)
brick.offset = 0.0
brick.inputs["Scale"].default_value = 0.35
brick.inputs["Mortar Size"].default_value = 0.008
brick.inputs["Mortar Smooth"].default_value = 0.2
brick.inputs["Color1"].default_value = (1.0, 1.0, 1.0, 1.0)
brick.inputs["Color2"].default_value = (0.94, 0.94, 0.94, 1.0)
brick.inputs["Mortar"].default_value = (0.35, 0.35, 0.35, 1.0)

mul_joint = nt.nodes.new("ShaderNodeMixRGB")
mul_joint.blend_type = 'MULTIPLY'
mul_joint.location = (120, 160)
mul_joint.inputs["Fac"].default_value = 0.85

# Painted yellow airport apron safety line along Y = -1.15 (parallel to forklift, visible in front-3/4!)
sep_xyz = nt.nodes.new("ShaderNodeSeparateXYZ")
sep_xyz.location = (-600, -450)

# Distance from Y = -1.15
sub_y = nt.nodes.new("ShaderNodeMath")
sub_y.operation = 'SUBTRACT'
sub_y.location = (-400, -450)
sub_y.inputs[1].default_value = -1.05

abs_y = nt.nodes.new("ShaderNodeMath")
abs_y.operation = 'ABSOLUTE'
abs_y.location = (-230, -450)

# Line width = 0.13m (half-width 0.065m)
less_y = nt.nodes.new("ShaderNodeMath")
less_y.operation = 'LESS_THAN'
less_y.location = (-60, -450)
less_y.inputs[1].default_value = 0.065

# Weathering mask on painted line so aggregate peeks through
line_wear = nt.nodes.new("ShaderNodeMath")
line_wear.operation = 'MULTIPLY'
line_wear.location = (120, -350)

mix_line = nt.nodes.new("ShaderNodeMixRGB")
mix_line.location = (360, 120)
mix_line.inputs["Color2"].default_value = (0.68, 0.36, 0.008, 1.0)  # Airport traffic yellow paint

# Roughness & Bump
map_rough = nt.nodes.new("ShaderNodeMapRange")
map_rough.location = (320, -100)
map_rough.inputs["From Min"].default_value = 0.2
map_rough.inputs["From Max"].default_value = 0.8
map_rough.inputs["To Min"].default_value = 0.72
map_rough.inputs["To Max"].default_value = 0.92

bump_apron = nt.nodes.new("ShaderNodeBump")
bump_apron.location = (340, -280)
bump_apron.inputs["Strength"].default_value = 0.18
bump_apron.inputs["Distance"].default_value = 0.008

nt.links.new(tc.outputs["Object"], n_macro.inputs["Vector"])
nt.links.new(tc.outputs["Object"], n_micro.inputs["Vector"])
nt.links.new(tc.outputs["Object"], brick.inputs["Vector"])
nt.links.new(tc.outputs["Object"], sep_xyz.inputs["Vector"])

nt.links.new(n_macro.outputs["Fac"], mix_n.inputs["Color1"])
nt.links.new(n_micro.outputs["Fac"], mix_n.inputs["Color2"])
nt.links.new(mix_n.outputs["Color"], ramp_conc.inputs["Fac"])
nt.links.new(ramp_conc.outputs["Color"], mul_joint.inputs["Color1"])
nt.links.new(brick.outputs["Color"], mul_joint.inputs["Color2"])

nt.links.new(sep_xyz.outputs["Y"], sub_y.inputs[0])
nt.links.new(sub_y.outputs["Value"], abs_y.inputs[0])
nt.links.new(abs_y.outputs["Value"], less_y.inputs[0])
nt.links.new(less_y.outputs["Value"], line_wear.inputs[0])
nt.links.new(n_micro.outputs["Fac"], line_wear.inputs[1])

# Make paint solid enough (boost wear fac)
paint_boost = nt.nodes.new("ShaderNodeMapRange")
paint_boost.location = (230, -350)
paint_boost.inputs["From Min"].default_value = 0.12
paint_boost.inputs["From Max"].default_value = 0.45
paint_boost.inputs["To Min"].default_value = 0.0
paint_boost.inputs["To Max"].default_value = 0.92
paint_boost.clamp = True

nt.links.new(line_wear.outputs["Value"], paint_boost.inputs["Value"])
nt.links.new(paint_boost.outputs["Result"], mix_line.inputs["Fac"])
nt.links.new(mul_joint.outputs["Color"], mix_line.inputs["Color1"])
nt.links.new(mix_line.outputs["Color"], bsdf.inputs["Base Color"])

nt.links.new(n_micro.outputs["Fac"], map_rough.inputs["Value"])
nt.links.new(map_rough.outputs["Result"], bsdf.inputs["Roughness"])
nt.links.new(n_micro.outputs["Fac"], bump_apron.inputs["Height"])
nt.links.new(bump_apron.outputs["Normal"], bsdf.inputs["Normal"])
nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

apron.data.materials.append(mat_apron)

# 9. World: Nishita Sky Texture (sun_elevation = 32 deg)
world = bpy.data.worlds.new("HarareApronWorld")
bpy.context.scene.world = world
world.use_nodes = True
wnt = world.node_tree
wnt.nodes.clear()

w_out = wnt.nodes.new("ShaderNodeOutputWorld")
w_bg = wnt.nodes.new("ShaderNodeBackground")
w_bg.inputs["Strength"].default_value = 0.13

sky = wnt.nodes.new("ShaderNodeTexSky")
sky.sky_type = 'NISHITA'
sky.sun_disc = True
sky.sun_size = math.radians(0.65)
sky.sun_intensity = 0.9
sky.sun_elevation = math.radians(32.0)
# Sun coming from front-right-high so front-3/4 hero side & forks are warmly lit with crisp shadow behind
sky.sun_rotation = math.radians(130.0)
sky.altitude = 1490.0  # Harare RGM Airport elevation (~1490m!)
sky.air_density = 1.0
sky.dust_density = 1.2
sky.ozone_density = 1.0

wnt.links.new(sky.outputs["Color"], w_bg.inputs["Color"])
wnt.links.new(w_bg.outputs["Background"], w_out.inputs["Surface"])

# 10. Hero Front-3/4 Camera
cam_data = bpy.data.cameras.new("HeroCam")
cam_data.lens = 44.0
cam_data.sensor_width = 36.0
cam_obj = bpy.data.objects.new("HeroCam", cam_data)
bpy.context.collection.objects.link(cam_obj)
bpy.context.scene.camera = cam_obj

# Forklift spans X:[-1.90, 1.13] (center ~ -0.38), Y:[-0.56, 0.56], Z:[0.0, 2.31]
cam_pos = mathutils.Vector((4.65, -4.75, 1.75))
target_pos = mathutils.Vector((-0.35, 0.0, 1.06))
cam_obj.location = cam_pos
direction = target_pos - cam_pos
cam_obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()

# 11. Cycles Render Settings
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 64
scene.cycles.use_denoising = True
try:
    scene.cycles.denoiser = 'OPENIMAGEDENOISE'
except TypeError:
    print("OIDN not compiled into system Blender; falling back cleanly")
    scene.cycles.use_denoising = False
scene.cycles.use_adaptive_sampling = True
scene.cycles.adaptive_threshold = 0.04
scene.cycles.time_limit = 240
scene.cycles.max_bounces = 4
scene.cycles.diffuse_bounces = 2
scene.cycles.glossy_bounces = 2
scene.cycles.transmission_bounces = 2
scene.cycles.transparent_max_bounces = 4
scene.cycles.caustics_reflective = False
scene.cycles.caustics_refractive = False
bpy.ops.wm.save_as_mainfile(filepath="/tmp/veh_v3/cargo_forklift/veh07_cargo_forklift.blend")

scene.render.resolution_x = 1600
scene.render.resolution_y = 900
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.filepath = OUT_PNG

scene.view_settings.view_transform = 'Filmic'
scene.view_settings.look = 'Medium High Contrast'
scene.view_settings.exposure = -0.75

print("Starting Cycles 1600x900 64-sample render...")
bpy.ops.render.render(write_still=True)
print("Render saved to", OUT_PNG)
