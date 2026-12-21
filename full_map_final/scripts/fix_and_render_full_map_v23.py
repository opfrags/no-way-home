import bpy, os, math
from mathutils import Vector

BLEND = "/tmp/Greater_Harare_Ultra_Master_v23.blend"
OUT_DIR = "/tmp/v23_panels"
os.makedirs(OUT_DIR, exist_ok=True)

bpy.ops.wm.open_mainfile(filepath=BLEND)
scene = bpy.context.scene

# 1. Fix Joina City black crown fascia + amber JOINA text using the EXACT center of halo_crown
for o in list(bpy.data.objects):
    if o.name.startswith("V23_Joina_BlackCrownFascia") or o.name.startswith("V23_Joina_AmberText"):
        bpy.data.objects.remove(o, do_unlink=True)

halo = next((o for o in bpy.data.objects if "GH_JCExt_JoinaExt_halo_crown" in o.name), None)
if halo:
    mw = halo.matrix_world
    pts = [mw @ Vector(c) for c in halo.bound_box]
    hcx = (min(p.x for p in pts) + max(p.x for p in pts)) * 0.5
    hcy = (min(p.y for p in pts) + max(p.y for p in pts)) * 0.5
    hz_min = min(p.z for p in pts)
    hz_max = max(p.z for p in pts)
    hrad = min((max(p.x for p in pts) - min(p.x for p in pts)) * 0.5,
               (max(p.y for p in pts) - min(p.y for p in pts)) * 0.5)
    drum_r = hrad * 0.78
    drum_z = hz_min - 2.6
    print(f"HALO exact: center=({hcx:.2f},{hcy:.2f}) z=[{hz_min:.2f},{hz_max:.2f}] hrad={hrad:.2f} -> drum_r={drum_r:.2f} drum_z={drum_z:.2f}")

    col_jc = bpy.data.collections.get("GH_JoinaCity_v22") or scene.collection
    black_mat = bpy.data.materials.get("V23_Joina_BlackCrownDrum")
    amber_mat = bpy.data.materials.get("V23_Joina_AmberGlow")

    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=drum_r, depth=5.2, end_fill_type='NGON', location=(hcx, hcy, drum_z))
    band = bpy.context.active_object
    band.name = "V23_Joina_BlackCrownFascia"
    band.data.materials.append(black_mat)
    for c in list(band.users_collection): c.objects.unlink(band)
    col_jc.objects.link(band)

    for idx, ang_deg in enumerate([45.0, 135.0, 225.0, 315.0]):
        bpy.ops.object.text_add(location=(0, 0, 0))
        txt = bpy.context.active_object
        txt.name = f"V23_Joina_AmberText_{idx}"
        txt.data.body = "JOINA"
        txt.data.size = 3.6
        txt.data.extrude = 0.22
        txt.data.align_x = 'CENTER'
        txt.data.align_y = 'CENTER'
        txt.data.materials.append(amber_mat)
        ang = math.radians(ang_deg)
        r_txt = drum_r + 0.25
        txt.location = (hcx + math.cos(ang) * r_txt, hcy + math.sin(ang) * r_txt, drum_z)
        txt.rotation_euler = (math.pi * 0.5, 0.0, ang + math.pi * 0.5)
        for c in list(txt.users_collection): c.objects.unlink(txt)
        col_jc.objects.link(txt)

# 2. Best-of-both RBZ: restore original octagonal blue-teal glass HERO_RBZ, hide stepped stone GH_RBZ
gh_rbz_hidden = 0
hero_rbz_restored = 0
for o in bpy.data.objects:
    if o.name.startswith("GH_RBZ_"):
        o.hide_viewport = True
        o.hide_render = True
        gh_rbz_hidden += 1
    elif o.name.startswith("HERO_RBZ"):
        o.hide_viewport = False
        o.hide_render = False
        hero_rbz_restored += 1
print(f"RBZ best-of-both check: restored original HERO_RBZ ({hero_rbz_restored} objs), hid stepped GH_RBZ ({gh_rbz_hidden} objs)")

bpy.ops.wm.save_as_mainfile(filepath=BLEND)
print("SAVED_UPDATED_V23")
