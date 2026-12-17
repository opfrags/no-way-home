extends SceneTree
## =============================================================================
## No Way Home (V11) — Cinematic Cutscene & Showcase Renderer (Lite / RAM-Safe)
## -----------------------------------------------------------------------------
## Renders 4 V11 cinematic showcase acts (180 frames @ 15fps = 12.0s) + 4 crisp
## 1280x720 hero stills in Godot 4.3 showcasing ALL V11 Harare upgrades:
##   - Rebuilt Joina City Exterior Shell + Ground Arcade + Vertical Core
##     (multi-story curved balconies, criss-crossing escalators, skylight) +
##     Julius Nyerere Way Streetscape (tall Royal Palms) + Centenary Footbridge
##     + Walkable Econet Tech Shop
##   - 4 Surrounding Harare CBD Buildings at real CBD positions around Joina
##     City (Harare Main Post Office, Jason Moyo Verandah Arcade, Julius Nyerere
##     Commercial Block, Old Mutual Centre)
##   - Protagonist V5 (fitted streetwear jersey, zero shoulder bulge), Aria
##     Blake, 16 authentic Black Zimbabwean Harare citizens shaded with
##     npc_variant_pbr.gdshader, and 4 AAA Harare vehicles
##   - Zero robotic gliding: per-frame 1:1 stride-matched V5ARPCharacterAnimator
##     locomotion + varied natural idle phases + grounded contact shadows
##   - Authentic Harare Highveld atmosphere (TONE_MAPPER_ACES exposure=0.88,
##     warm terracotta ground bounce, subtle Highveld horizon haze, warm cove
##     mall fill lights — zero white blowout)
## =============================================================================

const JOINA_ORIGIN := Vector3(-519.20, 0.0, 289.00)
const ECONET_POS := Vector3(-547.00, 0.0, 273.90)
# Inside Joina City NW Ground Arcade corridor: Econet Tech Shop glows directly
# behind Protagonist V5 while the grand curved Atrium opens ahead toward Aria.
const PROTAG_POS := Vector3(-539.50, 0.0, 283.20)
const ARIA_POS := Vector3(-536.60, 0.0, 284.40)

const FRAMES_DIR := "/working_dir/c_3751b31ea6c1fd78/mission1_cutscene_frames"
const STILLS_DIR := "/working_dir/c_3751b31ea6c1fd78/artifacts/file_generation/ttl=63d/output"
const NPC_VARIANT_SHADER_PATH := "res://assets/shaders/npc_variant_pbr.gdshader"

const RENDER_SIZE := Vector2i(1280, 720)
const RENDER_FPS: int = 15
const FRAMES_PER_ACT: int = 45

# Authentic Black Zimbabwean melanin palette presets (sRGB, matching npc_variant_pbr.gdshader)
const ZIM_SKIN_PALETTE: Array[Vector3] = [
	Vector3(0.16, 0.10, 0.07), # Deep Espresso
	Vector3(0.21, 0.13, 0.09), # Warm Ebony
	Vector3(0.29, 0.17, 0.11), # Rich Mahogany
	Vector3(0.36, 0.22, 0.14), # Dark Chestnut
	Vector3(0.45, 0.29, 0.19), # Warm Bronze
]

# Authentic Harare CBD everyday & smart-casual clothing palettes
const HARARE_OUTFIT_PALETTES: Array[Dictionary] = [
	{"hue": 0.00, "sat": 1.05, "val": 0.92, "tint": Vector3(0.88, 0.34, 0.24)}, # Terracotta / Rust
	{"hue": 0.08, "sat": 0.95, "val": 0.88, "tint": Vector3(0.92, 0.74, 0.28)}, # Harare Ochre Gold
	{"hue": -0.14, "sat": 0.92, "val": 0.84, "tint": Vector3(0.22, 0.42, 0.72)}, # Econet / Cobalt Blue
	{"hue": 0.26, "sat": 0.88, "val": 0.82, "tint": Vector3(0.20, 0.56, 0.38)}, # Zimbabwe Emerald
	{"hue": -0.06, "sat": 0.85, "val": 0.78, "tint": Vector3(0.58, 0.20, 0.26)}, # Joina Burgundy
	{"hue": 0.18, "sat": 0.60, "val": 0.95, "tint": Vector3(0.92, 0.89, 0.82)}, # Crisp Cream / Linen
	{"hue": -0.22, "sat": 0.75, "val": 0.72, "tint": Vector3(0.28, 0.32, 0.40)}, # CBD Charcoal Navy
	{"hue": 0.12, "sat": 0.90, "val": 0.86, "tint": Vector3(0.76, 0.48, 0.24)}, # Warm Savanna Amber
]

var _anim_nodes: Array[Dictionary] = []
var _arp_anim_script: GDScript = null
var _npc_variant_shader: Shader = null
var _fallback_white_tex: ImageTexture = null
var _contact_shadow_mat: StandardMaterial3D = null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(FRAMES_DIR)
	DirAccess.make_dir_recursive_absolute(STILLS_DIR)

	_arp_anim_script = load("res://scripts/v5/v5_arp_character_animator.gd") as GDScript
	_npc_variant_shader = load(NPC_VARIANT_SHADER_PATH) as Shader
	_fallback_white_tex = _create_white_texture()
	_contact_shadow_mat = _create_contact_shadow_material()

	root.size = RENDER_SIZE
	root.msaa_3d = Viewport.MSAA_DISABLED
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	root.use_taa = false
	root.use_debanding = false
	if root is Window:
		(root as Window).content_scale_size = RENDER_SIZE

	var world := Node3D.new()
	world.name = "Mission1CutsceneV11World"
	root.add_child(world)

	_setup_harare_highveld_atmosphere(world)
	_build_ground_pad(world)

	# 1. Rebuilt Joina City Precinct (Exterior Shell, Ground Arcade, Vertical Core,
	#    Curved Balconies + Skylight, Julius Nyerere Way Streetscape + Royal Palms,
	#    Centenary Footbridge)
	var joina := Node3D.new()
	joina.name = "JoinaCityV11"
	joina.position = JOINA_ORIGIN
	world.add_child(joina)

	var joina_modules: PackedStringArray = PackedStringArray([
		"res://assets/blender/joina_city/joina_city_exterior_shell.glb",
		"res://assets/blender/joina_city/joina_city_ground_arcade.glb",
		"res://assets/blender/joina_city/joina_city_atrium_verticals.glb",
		"res://assets/blender/joina_city/joina_city_floor1.glb",
		"res://assets/blender/joina_city/joina_city_floor2_skylight.glb",
		"res://assets/blender/joina_city/joina_city_ground_retail.glb",
		"res://assets/blender/joina_city/joina_city_block_roads.glb",
		"res://assets/blender/joina_city/joina_city_front_precinct_hero.glb",
		"res://assets/blender/joina_city/joina_harare_street_life.glb",
		"res://assets/blender/joina_city/joina_city_footbridge.glb",
	])
	var loaded_joina_count: int = 0
	for p: String in joina_modules:
		var n: Node3D = _load_glb(p)
		if n != null:
			joina.add_child(n)
			loaded_joina_count += 1
	print("[V11_CUTSCENE] Loaded ", loaded_joina_count, "/", joina_modules.size(), " Joina City V11 modules")

	# Warm balanced interior mall cove fill lights (prevents dark shadows & zero blowout)
	_setup_joina_interior_cove_lights(world)

	# 2. Surrounding 4 Harare CBD Buildings at their real CBD positions around Joina City
	var cbd_buildings: Array[Dictionary] = [
		{
			"name": "HarareMainPostOffice",
			"path": "res://assets/blender/central_harare/harare_main_post_office.glb",
			"pos": Vector3(-520.0, 0.0, 192.0),
			"yaw_deg": 13.8,
			"scale": 0.88,
		},
		{
			"name": "JasonMoyoVerandahArcade",
			"path": "res://assets/blender/central_harare/jason_moyo_verandah_arcade.glb",
			"pos": Vector3(-615.50, 0.0, 212.00),
			"yaw_deg": -2.5,
			"scale": 1.0,
		},
		{
			"name": "JuliusNyerereCommercialBlock",
			"path": "res://assets/blender/central_harare/julius_nyerere_commercial_block.glb",
			"pos": Vector3(-619.07, 0.0, 380.74),
			"yaw_deg": -3.5,
			"scale": 1.0,
		},
		{
			"name": "OldMutualCentre",
			"path": "res://assets/blender/central_harare/old_mutual_centre.glb",
			"pos": Vector3(137.97, 0.0, 21.26),
			"yaw_deg": 0.0,
			"scale": 1.0,
		},
	]
	var loaded_cbd_count: int = 0
	for bldg: Dictionary in cbd_buildings:
		var bnode: Node3D = _load_glb_foot_snapped(str(bldg["path"]))
		if bnode != null:
			bnode.name = str(bldg["name"])
			bnode.position = bldg["pos"] as Vector3
			bnode.rotation_degrees.y = float(bldg["yaw_deg"])
			var sc: float = float(bldg["scale"])
			bnode.scale = Vector3(sc, sc, sc)
			world.add_child(bnode)
			loaded_cbd_count += 1
	print("[V11_CUTSCENE] Loaded ", loaded_cbd_count, "/4 surrounding Harare CBD buildings")

	# 3. Walkable Joina City Econet Tech Shop (balanced warm-white retail lighting)
	var econet_glb: Node3D = _load_glb("res://assets/blender/joina_city/joina_econet_tech_shop.glb")
	if econet_glb != null:
		econet_glb.name = "EconetTechShop"
		econet_glb.position = ECONET_POS
		world.add_child(econet_glb)
		var shop_key := OmniLight3D.new()
		shop_key.position = ECONET_POS + Vector3(0.0, 3.0, -0.5)
		shop_key.light_color = Color(1.0, 0.96, 0.90)
		shop_key.light_energy = 0.72
		shop_key.omni_range = 13.0
		shop_key.shadow_enabled = false
		world.add_child(shop_key)

		var shop_door_glow := OmniLight3D.new()
		shop_door_glow.position = ECONET_POS + Vector3(0.0, 2.7, 5.2)
		shop_door_glow.light_color = Color(0.86, 0.93, 1.0)
		shop_door_glow.light_energy = 0.55
		shop_door_glow.omni_range = 10.5
		shop_door_glow.shadow_enabled = false
		world.add_child(shop_door_glow)

	# 4. Protagonist V5 (fitted streetwear jersey, zero shoulder bulge, grounded shadow)
	var protag: Node3D = _load_glb_foot_snapped("res://assets/characters/protagonist_streetwear.glb")
	if protag != null:
		protag.name = "ProtagonistV5"
		protag.position = PROTAG_POS
		protag.look_at_from_position(PROTAG_POS, ARIA_POS, Vector3.UP)
		protag.rotate_y(PI)
		_add_contact_shadow(protag, 0.42)
		world.add_child(protag)
		var pa: Node = _attach_animator(protag)
		_anim_nodes.append({
			"node": protag,
			"anim": pa,
			"base_pos": PROTAG_POS,
			"base_y": PROTAG_POS.y,
			"walk": Vector3.ZERO,
			"phase": 0.15,
			"speed": 0.0,
			"role": "protagonist",
		})

	# 5. Hero NPC Aria Blake (animated dialogue idle, grounded shadow)
	var aria: Node3D = _load_glb_foot_snapped("res://assets/characters/aria_blake.glb")
	if aria != null:
		aria.name = "AriaBlake"
		aria.position = ARIA_POS
		aria.look_at_from_position(ARIA_POS, PROTAG_POS, Vector3.UP)
		aria.rotate_y(PI)
		_add_contact_shadow(aria, 0.38)
		world.add_child(aria)
		var aa: Node = _attach_animator(aria)
		_anim_nodes.append({
			"node": aria,
			"anim": aa,
			"base_pos": ARIA_POS,
			"base_y": ARIA_POS.y,
			"walk": Vector3.ZERO,
			"phase": 1.35,
			"speed": 0.0,
			"role": "aria",
		})

	# 6. 16 Authentic Black Zimbabwean Harare Citizens (npc_variant_pbr.gdshader applied!)
	var npc_paths: PackedStringArray = PackedStringArray([
		"res://assets/characters/npcs/npc_casual_01.glb",
		"res://assets/characters/npcs/npc_casual_02.glb",
		"res://assets/characters/npcs/npc_casual_03.glb",
		"res://assets/characters/npcs/npc_everyday_01.glb",
		"res://assets/characters/npcs/npc_everyday_02.glb",
		"res://assets/characters/npcs/npc_everyday_03.glb",
		"res://assets/characters/npcs/npc_office_01.glb",
		"res://assets/characters/npcs/npc_youth_01.glb",
	])
	var npc_templates: Array[Node3D] = []
	for np: String in npc_paths:
		var tmpl: Node3D = _load_glb_foot_snapped(np)
		if tmpl != null:
			npc_templates.append(tmpl)

	if not npc_templates.is_empty():
		var citizen_specs: Array[Dictionary] = [
			# 2 grounded Econet Tech Shop attendants behind the white/red service counter
			{"pos": ECONET_POS + Vector3(-1.35, 0.02, -3.55), "yaw": 0.0, "walk": Vector3.ZERO, "min_x": -560.0, "max_x": -530.0},
			{"pos": ECONET_POS + Vector3(1.10, 0.02, -3.55), "yaw": 0.0, "walk": Vector3.ZERO, "min_x": -560.0, "max_x": -530.0},
			# 2 Econet Tech Shop customers browsing inside & near doorway
			{"pos": ECONET_POS + Vector3(-0.75, 0.02, 0.85), "yaw": PI, "walk": Vector3.ZERO, "min_x": -560.0, "max_x": -530.0},
			{"pos": ECONET_POS + Vector3(1.55, 0.02, 1.95), "yaw": PI - 0.30, "walk": Vector3.ZERO, "min_x": -560.0, "max_x": -530.0},
			# 6 Joina City Ground Atrium shoppers (mix of 1:1 stride-matched walkers & conversing pairs)
			{"pos": JOINA_ORIGIN + Vector3(-6.2, 0.0, -3.8), "yaw": 1.45, "walk": Vector3(1.15, 0.0, 0.12), "min_x": JOINA_ORIGIN.x - 10.5, "max_x": JOINA_ORIGIN.x + 10.5},
			{"pos": JOINA_ORIGIN + Vector3(5.8, 0.0, 3.4), "yaw": -1.62, "walk": Vector3(-1.10, 0.0, -0.08), "min_x": JOINA_ORIGIN.x - 10.5, "max_x": JOINA_ORIGIN.x + 10.5},
			{"pos": JOINA_ORIGIN + Vector3(-3.5, 0.0, 4.6), "yaw": 1.57, "walk": Vector3(1.05, 0.0, 0.0), "min_x": JOINA_ORIGIN.x - 10.5, "max_x": JOINA_ORIGIN.x + 10.5},
			{"pos": JOINA_ORIGIN + Vector3(4.2, 0.0, -4.8), "yaw": -1.57, "walk": Vector3(-1.08, 0.0, 0.0), "min_x": JOINA_ORIGIN.x - 10.5, "max_x": JOINA_ORIGIN.x + 10.5},
			{"pos": JOINA_ORIGIN + Vector3(-1.2, 0.0, 1.2), "yaw": 0.48, "walk": Vector3.ZERO, "min_x": -560.0, "max_x": -480.0},
			{"pos": JOINA_ORIGIN + Vector3(0.1, 0.0, 1.8), "yaw": -2.65, "walk": Vector3.ZERO, "min_x": -560.0, "max_x": -480.0},
			# 6 Exterior Jason Moyo Ave / Julius Nyerere Way sidewalk pedestrians under Royal Palms
			{"pos": Vector3(-544.0, 0.0, 260.6), "yaw": 1.57, "walk": Vector3(1.20, 0.0, 0.0), "min_x": -556.0, "max_x": -492.0},
			{"pos": Vector3(-534.0, 0.0, 260.2), "yaw": -1.57, "walk": Vector3(-1.12, 0.0, 0.0), "min_x": -556.0, "max_x": -492.0},
			{"pos": Vector3(-524.0, 0.0, 260.8), "yaw": 1.57, "walk": Vector3(1.18, 0.0, 0.0), "min_x": -556.0, "max_x": -492.0},
			{"pos": Vector3(-514.0, 0.0, 260.3), "yaw": -1.57, "walk": Vector3(-1.15, 0.0, 0.0), "min_x": -556.0, "max_x": -492.0},
			{"pos": Vector3(-505.0, 0.0, 260.7), "yaw": 1.57, "walk": Vector3(1.10, 0.0, 0.0), "min_x": -556.0, "max_x": -492.0},
			{"pos": Vector3(-552.0, 0.0, 272.0), "yaw": 0.0, "walk": Vector3(0.0, 0.0, 1.05), "min_x": -560.0, "max_x": -540.0},
		]
		for i: int in range(citizen_specs.size()):
			var cs: Dictionary = citizen_specs[i]
			var npc: Node3D = npc_templates[i % npc_templates.size()].duplicate() as Node3D
			npc.name = "HarareCitizen_%02d" % (i + 1)
			var p: Vector3 = cs["pos"] as Vector3
			npc.position = p
			npc.rotation.y = float(cs["yaw"])
			_apply_zimbabwean_npc_shader(npc, i)
			_add_contact_shadow(npc, 0.36)
			world.add_child(npc)
			var wv: Vector3 = cs["walk"] as Vector3
			var na: Node = _attach_animator(npc)
			_anim_nodes.append({
				"node": npc,
				"anim": na,
				"base_pos": p,
				"base_y": p.y,
				"walk": wv,
				"phase": float(i) * 0.63,
				"speed": wv.length(),
				"min_x": float(cs["min_x"]),
				"max_x": float(cs["max_x"]),
				"role": "citizen",
			})
		print("[V11_CUTSCENE] Spawned ", citizen_specs.size(), " authentic Black Zimbabwean Harare citizens (npc_variant_pbr.gdshader)")

	# 7. 4 Upgraded AAA PBR Harare Vehicles along Jason Moyo Ave
	var veh_specs: Array[Dictionary] = [
		{"path": "res://assets/vehicles/harare_kombi.glb", "pos": Vector3(-542.0, 0.0, 253.5), "yaw": 1.57, "vel": Vector3(4.2, 0.0, 0.0)},
		{"path": "res://assets/vehicles/mushikashika_sedan.glb", "pos": Vector3(-506.0, 0.0, 258.5), "yaw": -1.57, "vel": Vector3(-4.6, 0.0, 0.0)},
		{"path": "res://assets/vehicles/harare_hilux_bakkie.glb", "pos": Vector3(-560.0, 0.0, 253.5), "yaw": 1.57, "vel": Vector3(3.9, 0.0, 0.0)},
		{"path": "res://assets/vehicles/zrp_patrol_van.glb", "pos": Vector3(-488.0, 0.0, 258.5), "yaw": -1.57, "vel": Vector3(-3.8, 0.0, 0.0)},
	]
	var loaded_veh_count: int = 0
	for vs: Dictionary in veh_specs:
		var vnode: Node3D = _load_glb_foot_snapped(str(vs["path"]))
		if vnode != null:
			var p: Vector3 = vs["pos"] as Vector3
			vnode.position = p
			vnode.rotation.y = float(vs["yaw"])
			world.add_child(vnode)
			loaded_veh_count += 1
			_anim_nodes.append({
				"node": vnode,
				"base_pos": p,
				"base_y": p.y,
				"walk": vs["vel"] as Vector3,
				"phase": 0.0,
				"speed": 0.0,
				"is_vehicle": true,
			})
	print("[V11_CUTSCENE] Spawned ", loaded_veh_count, "/4 AAA Harare vehicles")

	var cam := Camera3D.new()
	cam.fov = 48.0
	cam.near = 0.08
	cam.far = 1100.0
	world.add_child(cam)
	cam.make_current()

	# Warm up every character animator with staggered natural phases so arms drop
	# cleanly from T-pose and idle/walk cycles are organically desynchronized!
	_warmup_character_animators()
	for _w: int in range(4):
		await process_frame

	# 4 V11 Showcase Acts (45 frames each = 180 frames @ 15fps = 12.0s + 4x 1280x720 stills)
	var acts: Array[Dictionary] = [
		{
			"name": "Act1_Joina_Interior_Atrium",
			"still": "V11_Cutscene_01_Joina_Interior_Atrium.png",
			"still_t": 0.52,
			"mode": "linear",
			"p0": JOINA_ORIGIN + Vector3(-9.5, 2.35, -7.2),
			"p1": JOINA_ORIGIN + Vector3(8.4, 6.10, 6.6),
			"t0": JOINA_ORIGIN + Vector3(2.2, 4.60, 1.8),
			"t1": JOINA_ORIGIN + Vector3(-2.4, 5.40, -1.6),
			"fov": 56.0,
			"dialogue_active": false,
		},
		{
			"name": "Act2_Protagonist_V5_Fitted",
			"still": "V11_Cutscene_02_Protagonist_V5_Fitted.png",
			"still_t": 0.50,
			"mode": "orbit",
			"orbit_center": PROTAG_POS + Vector3(0.0, 1.05, 0.0),
			"orbit_radius": 3.25,
			"orbit_yaw_start": 0.92,
			"orbit_yaw_end": 1.88,
			"orbit_h0": 1.38,
			"orbit_h1": 1.24,
			"fov": 40.0,
			"dialogue_active": false,
		},
		{
			"name": "Act3_Econet_And_Aria",
			"still": "V11_Cutscene_03_Econet_And_Aria.png",
			"still_t": 0.62,
			"mode": "linear",
			"p0": ECONET_POS + Vector3(-2.2, 1.85, 9.6),
			"p1": Vector3(-541.6, 1.56, 286.8),
			"t0": ECONET_POS + Vector3(1.2, 1.42, -1.4),
			"t1": (PROTAG_POS + ARIA_POS) * 0.5 + Vector3(0.25, 1.34, 0.0),
			"fov": 44.0,
			"dialogue_active": true,
		},
		{
			"name": "Act4_Harare_Exterior_Palms",
			"still": "V11_Cutscene_04_Harare_Exterior_Palms.png",
			"still_t": 0.72,
			"mode": "linear",
			"p0": Vector3(-542.0, 3.6, 250.0),
			"p1": Vector3(-574.0, 18.5, 224.0),
			"t0": Vector3(-526.0, 4.5, 276.0),
			"t1": Vector3(-522.0, 14.0, 286.0),
			"fov": 52.0,
			"dialogue_active": false,
		},
	]

	var dt: float = 1.0 / float(RENDER_FPS)
	var frame_idx: int = 0
	var total_t: float = 0.0

	for act: Dictionary in acts:
		cam.fov = float(act["fov"])
		var still_saved: bool = false
		var still_t: float = float(act["still_t"])
		var dialogue_active: bool = bool(act.get("dialogue_active", false))

		for f: int in range(FRAMES_PER_ACT):
			frame_idx += 1
			var u: float = float(f) / float(maxi(FRAMES_PER_ACT - 1, 1))
			var s: float = u * u * (3.0 - 2.0 * u)
			var cpos: Vector3
			var ctgt: Vector3

			if str(act.get("mode", "linear")) == "orbit":
				var center: Vector3 = act["orbit_center"] as Vector3
				var radius: float = float(act["orbit_radius"])
				var ang: float = lerpf(float(act["orbit_yaw_start"]), float(act["orbit_yaw_end"]), s)
				var ch: float = lerpf(float(act["orbit_h0"]), float(act["orbit_h1"]), s)
				cpos = Vector3(
					center.x + sin(ang) * radius,
					PROTAG_POS.y + ch,
					center.z + cos(ang) * radius
				)
				ctgt = center
			else:
				cpos = (act["p0"] as Vector3).lerp(act["p1"] as Vector3, s)
				ctgt = (act["t0"] as Vector3).lerp(act["t1"] as Vector3, s)

			cam.look_at_from_position(cpos, ctgt, Vector3.UP)

			_animate_scene(dt, total_t, dialogue_active)
			total_t += dt

			await process_frame
			await process_frame
			var img: Image = root.get_texture().get_image()
			img.save_png("%s/frame_%04d.png" % [FRAMES_DIR, frame_idx])

			if not still_saved and u >= still_t:
				still_saved = true
				var spath: String = "%s/%s" % [STILLS_DIR, str(act["still"])]
				img.save_png(spath)
				print("[V11_CUTSCENE] Saved 1280x720 hero still -> ", spath)

		print("[V11_CUTSCENE] Completed ", str(act["name"]), " (", frame_idx, "/180 frames)")

	print("[V11_CUTSCENE] ALL_DONE frames=", frame_idx, " size=", RENDER_SIZE)
	quit(0)


# =============================================================================
# CHARACTER ANIMATION & ZERO-GLIDING LOCOMOTION
# =============================================================================

func _attach_animator(char_node: Node3D) -> Node:
	if _arp_anim_script == null:
		return null
	var anim: Node = _arp_anim_script.new()
	char_node.add_child(anim)
	if anim.has_method("bind_character"):
		anim.call("bind_character", char_node)
	elif anim.has_method("bind_skeleton"):
		var skel: Skeleton3D = _find_skeleton(char_node)
		if skel != null:
			anim.call("bind_skeleton", skel, true, char_node)
	elif anim.has_method("setup"):
		anim.call("setup", char_node)
	return anim


func _warmup_character_animators() -> void:
	for idx: int in range(_anim_nodes.size()):
		var rec: Dictionary = _anim_nodes[idx]
		if bool(rec.get("is_vehicle", false)):
			continue
		var anim: Node = rec.get("anim", null) as Node
		if anim == null or not is_instance_valid(anim):
			continue
		var actual_speed: float = float(rec.get("speed", 0.0))
		var is_moving: bool = actual_speed > 0.01
		# Varied per-character phase pre-roll so idle & walking cycles are naturally staggered
		var phase_steps: int = 8 + (idx * 3) % 14
		for _s: int in range(phase_steps):
			_tick_character_animator(anim, 0.05, actual_speed, is_moving, false)


func _tick_character_animator(anim: Node, dt: float, actual_speed: float, is_moving: bool, is_talking: bool) -> void:
	if anim == null or not is_instance_valid(anim):
		return
	if anim.has_method("update_locomotion"):
		anim.call("update_locomotion", dt, actual_speed, is_moving, false)
	elif anim.has_method("update_animation"):
		var st: String = "walk" if is_moving else ("talk" if is_talking else "idle")
		anim.call("update_animation", dt, st, actual_speed, 0.0, 0.0, 1.35, 3.8, false)
	elif anim.has_method("set_speed"):
		anim.call("set_speed", actual_speed)


func _animate_scene(dt: float, t: float, dialogue_active: bool) -> void:
	for rec: Dictionary in _anim_nodes:
		var node: Node3D = rec["node"] as Node3D
		if not is_instance_valid(node):
			continue
		if bool(rec.get("is_vehicle", false)):
			var bp: Vector3 = rec["base_pos"] as Vector3
			var vel: Vector3 = rec["walk"] as Vector3
			var pos: Vector3 = bp + vel * t
			if pos.x > -472.0:
				pos.x -= 100.0
			elif pos.x < -572.0:
				pos.x += 100.0
			node.position = pos
		else:
			var wv: Vector3 = rec["walk"] as Vector3
			var actual_speed: float = wv.length()
			var is_moving: bool = actual_speed > 0.01
			var role: String = str(rec.get("role", "citizen"))
			var is_talking: bool = dialogue_active and (role == "aria" or (role == "protagonist" and fmod(t, 2.4) > 1.2))
			var anim: Node = rec.get("anim", null) as Node

			# Exact 1:1 per-frame locomotion speed so foot strides match ground translation
			_tick_character_animator(anim, dt, actual_speed, is_moving, is_talking)

			if is_moving:
				var next_pos: Vector3 = node.position + wv * dt
				var min_x: float = float(rec.get("min_x", -560.0))
				var max_x: float = float(rec.get("max_x", -490.0))
				if next_pos.x > max_x or next_pos.x < min_x:
					wv = -wv
					rec["walk"] = wv
					node.rotation.y = atan2(wv.x, wv.z)
					next_pos = node.position + wv * dt
				next_pos.y = float(rec["base_y"])
				node.position = next_pos
			else:
				node.position.y = float(rec["base_y"])


# =============================================================================
# AUTHENTIC BLACK ZIMBABWEAN NPC SHADER (npc_variant_pbr.gdshader)
# =============================================================================

func _apply_zimbabwean_npc_shader(visual_root: Node3D, variant_idx: int) -> void:
	if _npc_variant_shader == null:
		return
	var skin_rgb: Vector3 = ZIM_SKIN_PALETTE[variant_idx % ZIM_SKIN_PALETTE.size()]
	var outfit: Dictionary = HARARE_OUTFIT_PALETTES[variant_idx % HARARE_OUTFIT_PALETTES.size()]
	var hue_shift: float = float(outfit["hue"])
	var sat_scale: float = float(outfit["sat"])
	var val_scale: float = float(outfit["val"])
	var tint_rgb: Vector3 = outfit["tint"] as Vector3

	var stack: Array[Node] = [visual_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var surf_count: int = mi.mesh.get_surface_count()
				for s: int in range(surf_count):
					var base_mat: Material = mi.get_surface_override_material(s)
					if base_mat == null:
						base_mat = mi.mesh.surface_get_material(s)
					var albedo_tex: Texture2D = null
					var normal_tex: Texture2D = null
					var base_color := Color(1.0, 1.0, 1.0, 1.0)
					if base_mat is StandardMaterial3D:
						var sm: StandardMaterial3D = base_mat as StandardMaterial3D
						albedo_tex = sm.albedo_texture
						if sm.normal_enabled and sm.normal_texture != null:
							normal_tex = sm.normal_texture
						base_color = sm.albedo_color
					var sh_mat := ShaderMaterial.new()
					sh_mat.shader = _npc_variant_shader
					sh_mat.set_shader_parameter("albedo_tex", albedo_tex if albedo_tex != null else _fallback_white_tex)
					sh_mat.set_shader_parameter("base_color_factor", base_color)
					sh_mat.set_shader_parameter("skin_target_rgb", Color(skin_rgb.x, skin_rgb.y, skin_rgb.z, 1.0))
					sh_mat.set_shader_parameter("skin_melanin_strength", 0.90)
					sh_mat.set_shader_parameter("skin_roughness_override", 0.45)
					sh_mat.set_shader_parameter("skin_ambient_floor", 0.44)
					sh_mat.set_shader_parameter("skin_indoor_ambient_lift", 0.08)
					sh_mat.set_shader_parameter("cloth_hue_shift", hue_shift)
					sh_mat.set_shader_parameter("cloth_sat_scale", sat_scale)
					sh_mat.set_shader_parameter("cloth_val_scale", val_scale)
					sh_mat.set_shader_parameter("cloth_tint", Color(tint_rgb.x, tint_rgb.y, tint_rgb.z, 1.0))
					sh_mat.set_shader_parameter("cloth_tint_mix", 0.24)
					if normal_tex != null:
						sh_mat.set_shader_parameter("use_normal_map", true)
						sh_mat.set_shader_parameter("normal_tex", normal_tex)
					mi.set_surface_override_material(s, sh_mat)
		for ch: Node in cur.get_children():
			stack.append(ch)


func _create_white_texture() -> ImageTexture:
	var img: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 1.0))
	return ImageTexture.create_from_image(img)


func _create_contact_shadow_material() -> StandardMaterial3D:
	var img: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y: int in range(32):
		for x: int in range(32):
			var dx: float = (float(x) + 0.5) / 16.0 - 1.0
			var dy: float = (float(y) + 0.5) / 16.0 - 1.0
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf((1.0 - d) * (1.0 - d) * 0.55, 0.0, 0.55)
			img.set_pixel(x, y, Color(0.05, 0.04, 0.03, a))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.no_depth_test = false
	return mat


func _add_contact_shadow(char_node: Node3D, radius: float) -> void:
	if _contact_shadow_mat == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "ContactShadow"
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = pm
	mi.material_override = _contact_shadow_mat
	mi.position = Vector3(0.0, 0.015, 0.0)
	char_node.add_child(mi)


# =============================================================================
# HARARE HIGHVELD ATMOSPHERE & WARM INTERIOR MALL COVE LIGHTS
# =============================================================================

func _setup_harare_highveld_atmosphere(world: Node3D) -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	# Warm Harare Highveld (~1,490m elevation) late-afternoon sky & terracotta bounce
	sky_mat.sky_top_color = Color(0.24, 0.42, 0.70)
	sky_mat.sky_horizon_color = Color(0.95, 0.72, 0.48)
	sky_mat.ground_bottom_color = Color(0.26, 0.20, 0.17)
	sky_mat.ground_horizon_color = Color(0.72, 0.52, 0.38)
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.70
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.88

	# Subtle Harare Highveld horizon haze
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.86, 0.75, 0.62)
	env.fog_light_energy = 0.72
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.30
	env.fog_sun_scatter = 0.35

	env.glow_enabled = true
	env.glow_intensity = 0.26
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.25

	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

	# Warm Highveld golden-hour key sun
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24.0, 38.0, 0.0)
	sun.light_color = Color(1.0, 0.90, 0.74)
	sun.light_energy = 1.65
	sun.shadow_enabled = false
	world.add_child(sun)

	# Warm terracotta ground-bounce & sky-fill directional light
	var bounce := DirectionalLight3D.new()
	bounce.rotation_degrees = Vector3(32.0, -140.0, 0.0)
	bounce.light_color = Color(0.88, 0.68, 0.52)
	bounce.light_energy = 0.42
	bounce.shadow_enabled = false
	world.add_child(bounce)


func _setup_joina_interior_cove_lights(world: Node3D) -> void:
	# Balanced warm interior mall cove fill lights inside Joina City Atrium & NW Arcade
	var cove_specs: Array[Dictionary] = [
		{"pos": JOINA_ORIGIN + Vector3(0.0, 4.2, 0.0), "color": Color(1.0, 0.94, 0.84), "energy": 0.82, "range": 24.0},
		{"pos": JOINA_ORIGIN + Vector3(-8.0, 9.2, -5.0), "color": Color(1.0, 0.95, 0.86), "energy": 0.72, "range": 22.0},
		{"pos": JOINA_ORIGIN + Vector3(8.0, 9.2, 5.0), "color": Color(1.0, 0.95, 0.86), "energy": 0.72, "range": 22.0},
		{"pos": JOINA_ORIGIN + Vector3(0.0, 14.5, 0.0), "color": Color(0.98, 0.95, 0.88), "energy": 0.65, "range": 26.0},
		{"pos": PROTAG_POS + Vector3(1.5, 3.4, 0.5), "color": Color(1.0, 0.95, 0.86), "energy": 0.75, "range": 15.0},
	]
	for cs: Dictionary in cove_specs:
		var l := OmniLight3D.new()
		l.position = cs["pos"] as Vector3
		l.light_color = cs["color"] as Color
		l.light_energy = float(cs["energy"])
		l.omni_range = float(cs["range"])
		l.shadow_enabled = false
		world.add_child(l)


func _build_ground_pad(world: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1800.0, 1800.0)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.27, 0.24)
	mat.roughness = 0.92
	mi.material_override = mat
	mi.position = Vector3(JOINA_ORIGIN.x, -0.05, JOINA_ORIGIN.z)
	world.add_child(mi)


# =============================================================================
# GLB LOADING & FOOT-SNAPPING UTILITIES
# =============================================================================

func _load_glb(res_path: String) -> Node3D:
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(abs_path, state) != OK:
		return null
	return doc.generate_scene(state) as Node3D


func _load_glb_foot_snapped(res_path: String) -> Node3D:
	var loaded: Node3D = _load_glb(res_path)
	if loaded == null:
		return null
	var wrapper := Node3D.new()
	wrapper.add_child(loaded)
	var min_y: float = _find_min_y(loaded, Transform3D.IDENTITY)
	if min_y != INF and absf(min_y) < 10.0:
		loaded.position.y -= min_y
	return wrapper


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for ch: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(ch)
		if found != null:
			return found
	return null


func _find_min_y(node: Node, parent_xform: Transform3D) -> float:
	var xf: Transform3D = parent_xform
	if node is Node3D:
		xf = parent_xform * (node as Node3D).transform
	var best: float = INF
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var aabb: AABB = mi.mesh.get_aabb()
			for ix: int in range(2):
				for iy: int in range(2):
					for iz: int in range(2):
						var c := Vector3(
							aabb.position.x + aabb.size.x * float(ix),
							aabb.position.y + aabb.size.y * float(iy),
							aabb.position.z + aabb.size.z * float(iz)
						)
						var wc: Vector3 = xf * c
						if wc.y < best:
							best = wc.y
	for ch: Node in node.get_children():
		var sub: float = _find_min_y(ch, xf)
		if sub < best:
			best = sub
	return best
