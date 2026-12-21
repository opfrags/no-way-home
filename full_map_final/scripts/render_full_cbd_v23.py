import bpy, os, sys
from mathutils import Vector

shot = sys.argv[-1]
OUT_DIR = "/tmp/v23_panels"
os.makedirs(OUT_DIR, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath="/tmp/Greater_Harare_Ultra_Master_v23.blend")
scene = bpy.context.scene

# Keep EVERY building, tree, road, terrain, grass, rock, vehicle, and landmark within 2.4km of CBD!
# Only cull in-memory: (a) invisible interior furniture inside closed buildings, (b) far suburbs > 2.4km away
cbd_center = Vector((-195.0, -50.0, 40.0))
kept = 0
culled = 0
for o in bpy.data.objects:
    if o.type != 'MESH' or o.hide_render:
        continue
    nm = o.name
    if any(k in nm for k in ("Terrain", "DEM", "Road", "Street", "Arterial", "OSM", "Building", "Tree", "Jacaranda", "Grass", "Rock", "Plinth", "HERO_", "GH_JCExt", "GH_JCFc", "GH_JCFb", "GH_EG_", "GH_Meikles", "GH_FirstSt", "GH_AfricaUnity", "GH_Parliament", "GH_Anglican", "GH_PostOffice", "GH_Herald", "GH_TownHouse", "GH_Batanai", "GH_CenturyMall", "GH_OldMutual", "GH_Veh_", "GH_harare_", "V23_Joina")):
        if any(far in nm for far in ("RGM", "NSS", "SLV", "SamLevys", "Msasa", "Matapi", "Mbare", "Chiremba", "UZ_", "Borrowdale", "Avondale", "MtPleasant", "HeroesAcre", "GH_JCEconet")):
            o.hide_render = True
            culled += 1
        else:
            kept += 1
        continue
    if nm.startswith(("INT_", "V16_", "V19_", "V11_", "GH_JCEconet_")):
        o.hide_render = True
        culled += 1
        continue
    dist = (o.matrix_world.translation - cbd_center).xy.length
    if dist > 2400.0 and o.dimensions.length < 500.0:
        o.hide_render = True
        culled += 1
    else:
        kept += 1

print(f"[{shot}] Kept {kept:,} full-city objects visible, culled {culled:,} distant/indoor-only objects", flush=True)

scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.use_denoising = False
scene.cycles.samples = 18
scene.cycles.max_bounces = 2
scene.cycles.diffuse_bounces = 1
scene.cycles.glossy_bounces = 1
scene.cycles.transmission_bounces = 1
scene.render.use_simplify = True
scene.cycles.texture_limit_render = '512'
scene.render.resolution_x = 960
scene.render.resolution_y = 540
scene.render.image_settings.file_format = 'PNG'
scene.render.threads_mode = 'FIXED'
scene.render.threads = 2

JCX, JCY = -487.5, -267.2
jc_z0 = next((o.location.z for o in bpy.data.objects if "GH_JCExt_ROOT" in o.name), 28.6)

views = {
    "aerial":  ("full_map_cbd_aerial_v23.png",    (-240.0, -760.0, 290.0), (-195.0, -55.0, 48.0), 24.0),
    "joina":   ("full_map_joina_skyline_v23.png", (JCX + 105.0, JCY + 118.0, jc_z0 + 44.0), (JCX, JCY, jc_z0 + 52.0), 26.0),
    "topdown": ("full_map_topdown_v23.png",       (-195.0, -45.0, 960.0),  (-195.0, -44.0, 40.0), 26.0),
}
fname, loc, tgt, lens = views[shot]
cam = scene.camera
cam.location = Vector(loc)
cam.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
cam.data.lens = lens
cam.data.clip_start = 0.5
cam.data.clip_end = 5000.0
out = os.path.join(OUT_DIR, fname)
scene.render.filepath = out
bpy.ops.render.render(write_still=True)
print(f"OK_SAVED {out}", flush=True)
