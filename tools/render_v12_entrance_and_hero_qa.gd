extends SceneTree
## =============================================================================
## No Way Home (V12) — Joina City Entrance & Protagonist V6 In-Game Visual QA
## -----------------------------------------------------------------------------
## Loads res://scenes/v5/v5_harare_cbd_test.tscn with RAM-optimized selective
## subsystem mounting (never modifies project.godot or the game scene), mounts
## res://assets/joina_city/joina_city_entrance_forecourt.glb if present on disk
## (gracefully skipping if absent), applies realistic Harare afternoon sunlight
## + subtle warm interior lobby fill lighting behind Joina City's recessed glass
## sliding doors, and renders 4 crisp 1280x720 PNGs into:
##   /working_dir/c_3751b31ea6c1fd78/v11_previews/
##
## Shots:
##   1. v12_ingame_01_joina_entrance_closeup.png
##   2. v12_ingame_02_joina_podium_tower.png
##   3. v12_ingame_03_protagonist_at_joina.png
##   4. v12_ingame_04_protagonist_arms_shoes_closeup.png
##
## Run via:
##   xvfb-run -a -s "-screen 0 1280x720x24" \
##     /working_dir/c_3751b31ea6c1fd78/godot43/Godot_v4.3-stable_linux.x86_64 \
##     --rendering-driver opengl3 \
##     --audio-driver Dummy \
##     --path /working_dir/c_3751b31ea6c1fd78/Game_Version_5_Persist \
##     --script tools/render_v12_entrance_and_hero_qa.gd
## =============================================================================

const SCENE_PATH: String = "res://scenes/v5/v5_harare_cbd_test.tscn"
const FORECOURT_GLB_PATH: String = "res://assets/joina_city/joina_city_entrance_forecourt.glb"
const OUT_DIR: String = "/working_dir/c_3751b31ea6c1fd78/v11_previews"
const SHOT_SIZE: Vector2i = Vector2i(1280, 720)

## Exact Joina City anchor (synced with v5_cbd_showcase_loader.gd & joina_city_v2_loader.gd)
const JOINA_WORLD_ORIGIN: Vector3 = Vector3(-519.20, 0.0, 289.00)
## Local NE Curved Drum Entrance: center (27.5, Y, -21.5), R_OUT = 10.45, facing NE (+0.707, 0, -0.707)
const NE_ENTRANCE_LOCAL: Vector3 = Vector3(34.5, 0.0, -28.5)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var t_start_ms: int = Time.get_ticks_msec()
	var opts: Dictionary = _parse_args()
	var enabled_shots: Dictionary = opts["shots"] as Dictionary
	var prune_dist: float = float(opts["prune_dist"])

	var dir_err: Error = DirAccess.make_dir_recursive_absolute(OUT_DIR)
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		printerr("[V12_QA] Failed creating output dir: ", OUT_DIR, " err=", dir_err)
		quit(1)
		return

	# Software llvmpipe viewport setup (never modifies project.godot)
	root.size = SHOT_SIZE
	if root is Window:
		(root as Window).content_scale_size = SHOT_SIZE
	root.msaa_3d = Viewport.MSAA_DISABLED
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	root.positional_shadow_atlas_size = 1024
	root.use_debanding = false

	print("[V12_QA] Loading scene: ", SCENE_PATH, " | shots=", enabled_shots.keys(), " | prune_dist=", prune_dist, "m")

	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		printerr("[V12_QA] Failed to load PackedScene: ", SCENE_PATH)
		quit(1)
		return

	var scene_root: Node = packed.instantiate()
	if scene_root == null:
		printerr("[V12_QA] Failed to instantiate scene: ", SCENE_PATH)
		quit(1)
		return

	# RAM-optimized selective build around Joina City
	if scene_root.get("auto_build_on_ready") != null:
		scene_root.set("auto_build_on_ready", false)
		root.add_child(scene_root)
		await _build_v12_showcase_scene(scene_root, prune_dist)
	else:
		root.add_child(scene_root)
		await _wait_frames(2)

	await _wait_physics_frames(2)

	# Mount optional V12 entrance forecourt GLB at runtime if present and not already loaded
	var forecourt_mounted: bool = _ensure_entrance_forecourt_mounted(scene_root)
	print("[V12_QA] entrance_forecourt_glb_present=", FileAccess.file_exists(ProjectSettings.globalize_path(FORECOURT_GLB_PATH)),
		" mounted=", forecourt_mounted)

	# Apply realistic Harare afternoon sunlight + warm interior lobby fill behind recessed glass sliding doors
	_apply_harare_afternoon_and_lobby_lighting(scene_root)

	# Resolve playable protagonist & ensure active idle pose (not T-pose)
	var player: Node3D = _get_player(scene_root)
	if player != null:
		if player.has_method("select_character"):
			var active_id: String = str(player.call("get_active_character_id")) if player.has_method("get_active_character_id") else ""
			if active_id != "protagonist":
				player.call("select_character", "protagonist")
				await _wait_frames(2)
		if player.has_method("set_input_locked"):
			player.call("set_input_locked", true)

	# Hide all CanvasLayer HUDs for clean 3D showcase captures
	var ui_layers: Array[CanvasLayer] = _collect_canvas_layers(scene_root)
	_set_canvas_layers_visible(ui_layers, false)

	var cam := Camera3D.new()
	cam.name = "V12QACamera"
	cam.near = 0.06
	cam.far = 420.0
	cam.fov = 48.0
	scene_root.add_child(cam)
	cam.current = true

	var saved_count: int = 0
	var requested_count: int = enabled_shots.size()

	# -------------------------------------------------------------------------
	# SHOT 01: Street-level close-up of Joina City's curved Alucobond corner
	#          entrance, 3D "JOINA CITY" + tower logo, recessed glass sliding
	#          doors, canopy, steps & bollards (real Harare photo perspective)
	# -------------------------------------------------------------------------
	if enabled_shots.has(1):
		var t0: int = Time.get_ticks_msec()
		# Park player clear of entrance close-up framing
		if player != null:
			_place_player(player, JOINA_WORLD_ORIGIN + Vector3(-12.0, _sample_ground(scene_root, JOINA_WORLD_ORIGIN.x - 12.0, JOINA_WORLD_ORIGIN.z - 34.0), -34.0), 0.0)
		var gy1: float = _sample_ground(scene_root, JOINA_WORLD_ORIGIN.x + 48.5, JOINA_WORLD_ORIGIN.z - 42.5)
		var cam1_pos: Vector3 = JOINA_WORLD_ORIGIN + Vector3(48.8, gy1 + 2.15, -43.2)
		var cam1_tgt: Vector3 = JOINA_WORLD_ORIGIN + Vector3(33.2, gy1 + 5.65, -27.2)
		_aim_camera(cam, cam1_pos, cam1_tgt, 48.0)
		if await _capture_shot("v12_ingame_01_joina_entrance_closeup.png", t0):
			saved_count += 1

	# -------------------------------------------------------------------------
	# SHOT 02: Medium-wide hero shot from Julius Nyerere Way showing Joina
	#          City's full corner entrance, Pick n Pay / Edgars / Econet podium,
	#          and teal/cream tower rising overhead
	# -------------------------------------------------------------------------
	if enabled_shots.has(2):
		var t0: int = Time.get_ticks_msec()
		if player != null:
			_place_player(player, JOINA_WORLD_ORIGIN + Vector3(-12.0, _sample_ground(scene_root, JOINA_WORLD_ORIGIN.x - 12.0, JOINA_WORLD_ORIGIN.z - 34.0), -34.0), 0.0)
		var gy2: float = _sample_ground(scene_root, JOINA_WORLD_ORIGIN.x + 48.2, JOINA_WORLD_ORIGIN.z - 42.8)
		var cam2_pos: Vector3 = JOINA_WORLD_ORIGIN + Vector3(48.2, gy2 + 2.2, -42.8)
		var cam2_tgt: Vector3 = JOINA_WORLD_ORIGIN + Vector3(14.0, gy2 + 29.0, -8.0)
		_aim_camera(cam, cam2_pos, cam2_tgt, 74.0)
		if await _capture_shot("v12_ingame_02_joina_podium_tower.png", t0):
			saved_count += 1

	# -------------------------------------------------------------------------
	# SHOT 03: Full-body 3/4 shot of Protagonist V6 standing naturally on the
	#          Joina City entrance plaza in Harare sunlight
	# -------------------------------------------------------------------------
	if enabled_shots.has(3):
		var t0: int = Time.get_ticks_msec()
		var p3_xz := Vector2(JOINA_WORLD_ORIGIN.x + 42.2, JOINA_WORLD_ORIGIN.z - 36.6)
		var p3_gy: float = _sample_ground(scene_root, p3_xz.x, p3_xz.y)
		# Face NE (+X, -Z) away from Joina City curved Alucobond entrance toward camera
		var p3_yaw: float = 2.356
		var p3_pos := Vector3(p3_xz.x, p3_gy, p3_xz.y)
		_place_player(player, p3_pos, p3_yaw)
		await _wait_frames(3)
		_ground_player_feet(player, p3_gy)
		await _wait_frames(2)
		var p3_actual: Vector3 = Vector3(p3_xz.x, p3_gy, p3_xz.y)
		_aim_hero_portrait(cam, p3_actual, p3_yaw, 2.95, 0.65, 1.15, 0.94, 44.0)
		if await _capture_shot("v12_ingame_03_protagonist_at_joina.png", t0):
			saved_count += 1

	# -------------------------------------------------------------------------
	# SHOT 04: Split close-up showing Protagonist V6's arms / jacket / tee
	#          texture (left half) and AF1 sneakers on the ground (right half)
	# -------------------------------------------------------------------------
	if enabled_shots.has(4):
		var t0: int = Time.get_ticks_msec()
		var p4_xz := Vector2(JOINA_WORLD_ORIGIN.x + 42.2, JOINA_WORLD_ORIGIN.z - 36.6)
		var p4_gy: float = _sample_ground(scene_root, p4_xz.x, p4_xz.y)
		var p4_yaw: float = 2.356
		var p4_pos := Vector3(p4_xz.x, p4_gy, p4_xz.y)
		_place_player(player, p4_pos, p4_yaw)
		await _wait_frames(2)
		_ground_player_feet(player, p4_gy)
		await _wait_frames(2)
		var p4_actual: Vector3 = Vector3(p4_xz.x, p4_gy, p4_xz.y)

		# Left panel capture: tight 3/4 close-up of arms, torso, jacket/tee weave & watch
		_aim_hero_portrait(cam, p4_actual, p4_yaw, 1.18, 0.34, 1.24, 1.18, 36.0)
		var img_upper: Image = await _grab_frame()

		# Right panel capture: low-angle tight close-up of denim cuffs & AF1 sneakers on plaza
		_aim_hero_portrait(cam, p4_actual, p4_yaw, 1.05, 0.36, 0.34, 0.16, 36.0)
		var img_shoes: Image = await _grab_frame()

		if _save_split_composite("v12_ingame_04_protagonist_arms_shoes_closeup.png", img_upper, img_shoes, t0):
			saved_count += 1

	var total_s: float = float(Time.get_ticks_msec() - t_start_ms) / 1000.0
	print("[V12_QA] COMPLETE saved=", saved_count, "/", requested_count, " in ", snappedf(total_s, 0.1), "s -> ", OUT_DIR)
	quit(0 if saved_count == requested_count else 1)


# =============================================================================
# RAM-OPTIMIZED SCENE BUILDER (NEVER MODIFIES GAME SCENE)
# =============================================================================

func _build_v12_showcase_scene(scene_root: Node, prune_dist: float) -> void:
	scene_root.call("_ensure_hierarchy")
	var lighting_root: Node3D = scene_root.get("lighting_root") as Node3D
	var ground_root: Node3D = scene_root.get("ground_root") as Node3D
	var roads_root: Node3D = scene_root.get("roads_root") as Node3D
	var architecture_root: Node3D = scene_root.get("architecture_root") as Node3D
	var streetscape_root: Node3D = scene_root.get("streetscape_root") as Node3D
	var landmarks_root: Node3D = scene_root.get("landmarks_root") as Node3D
	var joina_xz := Vector2(JOINA_WORLD_ORIGIN.x, JOINA_WORLD_ORIGIN.z)

	# 1. Harare Highveld Lighting
	var lighting_src: String = str(scene_root.call(
		"_mount_subsystem",
		scene_root.get("LIGHTING_CANDIDATES"), "V5HarareLighting", lighting_root,
		PackedStringArray(["build_lighting", "setup"])
	))
	if lighting_src == "not_found":
		scene_root.call("_setup_highveld_lighting_fallback")
	scene_root.call("_cache_lighting_nodes")
	scene_root.call("apply_time_of_day", 0)

	# 2. CBD Urban Ground
	var ground_src: String = str(scene_root.call(
		"_mount_subsystem",
		scene_root.get("URBAN_GROUND_CANDIDATES"), "V5CBDUrbanGround", ground_root,
		PackedStringArray(["build_cbd_ground", "build_ground", "setup", "build"])
	))
	if ground_src == "not_found":
		scene_root.call("_build_urban_concrete_fallback")

	# 3. Harare CBD Road Network
	roads_root.position.y = 0.0
	scene_root.call(
		"_mount_subsystem",
		scene_root.get("ROADS_CANDIDATES"), "V5CBDRoads", roads_root,
		PackedStringArray(["setup", "build_roads", "build_cbd_roads", "build"])
	)

	# 4. Nearby Commercial CBD Architecture (spatially pruned around Joina City)
	var arch_candidates: PackedStringArray = scene_root.get("ARCHITECTURE_CANDIDATES") as PackedStringArray
	var arch_node: Node = null
	for path: String in arch_candidates:
		if ResourceLoader.exists(path) or FileAccess.file_exists(path):
			var res: Resource = load(path)
			if res != null:
				arch_node = scene_root.call("_instantiate_resource", res) as Node
				if arch_node != null:
					arch_node.name = "V5CBDArchitecture"
					if arch_node.get("auto_build_on_ready") != null:
						arch_node.set("auto_build_on_ready", false)
					architecture_root.add_child(arch_node)
					scene_root.set("architecture_node", arch_node)
					break
	if is_instance_valid(arch_node):
		if arch_node.has_method("register_hero_exclusion"):
			arch_node.call("register_hero_exclusion", "joina_city_wave3", Vector2(-519.2, 289.0), 42.0)
			arch_node.call("register_hero_exclusion", "harare_main_post_office", Vector2(-520.0, 192.0), 36.0)
			arch_node.call("register_hero_exclusion", "jason_moyo_verandah_arcade", Vector2(-615.50, 212.00), 19.0)
			arch_node.call("register_hero_exclusion", "julius_nyerere_commercial_block", Vector2(-619.07, 380.74), 22.5)
		if arch_node.has_method("build_district_buildings") and FileAccess.file_exists("res://data/osm/cbd_core.json"):
			var raw_text: String = FileAccess.get_file_as_string("res://data/osm/cbd_core.json")
			var parsed: Variant = JSON.parse_string(raw_text)
			if parsed is Dictionary and (parsed as Dictionary).has("buildings"):
				var all_b: Array = (parsed as Dictionary)["buildings"] as Array
				var kept_b: Array = []
				var origin_lat: float = -17.8292
				var origin_lon: float = 31.0522
				var m_per_lon: float = 111320.0 * cos(deg_to_rad(origin_lat))
				var m_per_lat: float = 110574.0
				for b: Variant in all_b:
					if not (b is Dictionary):
						continue
					var pts: Variant = (b as Dictionary).get("pts", [])
					if not (pts is Array) or (pts as Array).is_empty():
						continue
					var p0: Variant = (pts as Array)[0]
					if not (p0 is Array) or (p0 as Array).size() < 2:
						continue
					var bx: float = (float((p0 as Array)[1]) - origin_lon) * m_per_lon
					var bz: float = -(float((p0 as Array)[0]) - origin_lat) * m_per_lat
					if Vector2(bx, bz).distance_to(joina_xz) <= prune_dist:
						kept_b.append(b)
				arch_node.call("build_district_buildings", architecture_root, kept_b, "cbd_core", scene_root)

	# 5. Streetscape Props
	scene_root.call(
		"_mount_subsystem",
		scene_root.get("STREETSCAPE_CANDIDATES"), "V5CBDStreetscape", streetscape_root,
		PackedStringArray(["build_streetscape", "build_cbd_streetscape", "setup", "build"])
	)

	# 6. Joina City + Nearby CBD Landmarks
	var landmarks_list: Array = scene_root.get("CBD_LANDMARKS") as Array
	for lm: Dictionary in landmarks_list:
		var lid: String = str(lm.get("id", ""))
		var glb_name: String = str(lm.get("glb", ""))
		var pos: Vector3 = lm.get("pos", Vector3.ZERO) as Vector3
		var yaw_deg: float = float(lm.get("yaw_deg", 0.0))
		var lm_scale: float = float(lm.get("scale", 1.0))
		var pos_xz := Vector2(pos.x, pos.z)
		if lid != "joina_city_tower" and pos_xz.distance_to(joina_xz) > prune_dist:
			continue

		var inst: Node3D = null
		if lid == "joina_city_tower" and glb_name.ends_with(".gd"):
			var v2_script: Resource = load(glb_name)
			if v2_script != null:
				var v2_node: Node = scene_root.call("_instantiate_resource", v2_script) as Node
				if v2_node is Node3D:
					if v2_node.get("exterior_only_mode") != null:
						v2_node.set("exterior_only_mode", true)
					if v2_node.get("enable_interior_lights") != null:
						v2_node.set("enable_interior_lights", false)
					if v2_node.get("enable_reflection_probes") != null:
						v2_node.set("enable_reflection_probes", false)
					inst = v2_node as Node3D
		else:
			var glb_path: String = str(scene_root.call("_find_glb_path", glb_name))
			if glb_path != "" and (FileAccess.file_exists(glb_path) or ResourceLoader.exists(glb_path)):
				inst = scene_root.call("_load_glb_node", glb_path) as Node3D
		if inst == null:
			continue
		inst.name = lid
		var gy: float = float(scene_root.call("get_ground_height", pos.x, pos.z))
		inst.position = Vector3(pos.x, gy, pos.z)
		inst.rotation_degrees.y = yaw_deg
		if not is_equal_approx(lm_scale, 1.0):
			inst.scale = Vector3.ONE * lm_scale
		landmarks_root.add_child(inst)

	# 7. Playable Protagonist + AnimationDriver
	scene_root.call("_setup_freya_with_driver")
	await _wait_frames(2)


# =============================================================================
# RUNTIME FORECOURT MOUNT & HARARE AFTERNOON + LOBBY LIGHTING
# =============================================================================

func _ensure_entrance_forecourt_mounted(scene_root: Node) -> bool:
	var joina_node: Node3D = scene_root.find_child("joina_city_tower", true, false) as Node3D
	if joina_node != null and joina_node.has_method("get_loaded_module"):
		var existing: Variant = joina_node.call("get_loaded_module", "entrance_forecourt")
		if existing != null and is_instance_valid(existing):
			return true

	var abs_path: String = ProjectSettings.globalize_path(FORECOURT_GLB_PATH)
	if not ResourceLoader.exists(FORECOURT_GLB_PATH) and not FileAccess.file_exists(abs_path):
		return false

	var inst: Node3D = null
	if ResourceLoader.exists(FORECOURT_GLB_PATH):
		var res: Resource = load(FORECOURT_GLB_PATH)
		if res is PackedScene:
			inst = (res as PackedScene).instantiate() as Node3D
	if inst == null and FileAccess.file_exists(abs_path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(abs_path, state) == OK:
			inst = doc.generate_scene(state) as Node3D
	if inst == null:
		return false

	inst.name = "JoinaV12_EntranceForecourtRuntime"
	if joina_node != null:
		joina_node.add_child(inst)
		if joina_node.has_method("_tune_materials_recursive"):
			joina_node.call("_tune_materials_recursive", inst, "entrance_forecourt")
	else:
		inst.position = JOINA_WORLD_ORIGIN
		scene_root.add_child(inst)
	return true


func _apply_harare_afternoon_and_lobby_lighting(scene_root: Node) -> void:
	# Tune existing DirectionalLights & WorldEnvironment for crisp Harare afternoon sun
	var primary_sun: DirectionalLight3D = null
	var stack: Array[Node] = [scene_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is DirectionalLight3D:
			var dl: DirectionalLight3D = cur as DirectionalLight3D
			if primary_sun == null:
				primary_sun = dl
			else:
				dl.light_energy = 0.0
		elif cur is OmniLight3D or cur is SpotLight3D:
			(cur as Light3D).shadow_enabled = false
		elif cur is WorldEnvironment:
			var env: Environment = (cur as WorldEnvironment).environment
			if env != null:
				env.tonemap_mode = Environment.TONE_MAPPER_ACES
				env.tonemap_exposure = 0.94
				env.ambient_light_color = Color(0.98, 0.94, 0.87)
				env.ambient_light_energy = 0.42
				env.glow_enabled = false
				env.ssao_enabled = false
				env.ssil_enabled = false
				env.sdfgi_enabled = false
				env.ssr_enabled = false
				env.volumetric_fog_enabled = false
		for ch: Node in cur.get_children():
			stack.append(ch)

	if primary_sun == null:
		primary_sun = DirectionalLight3D.new()
		primary_sun.name = "V12HarareAfternoonSun"
		scene_root.add_child(primary_sun)

	# Warm Harare Highveld afternoon sun angled to graze the NE Alucobond corner,
	# North podium signage, and the Protagonist on the entrance plaza
	primary_sun.rotation_degrees = Vector3(-34.0, 28.0, 0.0)
	primary_sun.light_color = Color(1.0, 0.94, 0.84)
	primary_sun.light_energy = 1.28
	primary_sun.shadow_enabled = false

	# Subtle warm interior lobby fill lights behind Joina City's recessed glass sliding doors
	var lobby_rig := Node3D.new()
	lobby_rig.name = "V12JoinaLobbyFillRig"
	scene_root.add_child(lobby_rig)

	var lobby_specs: Array[Dictionary] = [
		{
			"name": "NELobbyFill_Center",
			"pos": JOINA_WORLD_ORIGIN + Vector3(33.2, 2.75, -27.2),
			"color": Color(1.0, 0.88, 0.68),
			"energy": 2.8,
			"range": 14.0,
		},
		{
			"name": "NELobbyFill_CanopyBounce",
			"pos": JOINA_WORLD_ORIGIN + Vector3(35.2, 3.85, -29.2),
			"color": Color(1.0, 0.91, 0.76),
			"energy": 1.35,
			"range": 10.5,
		},
		{
			"name": "NorthLobbyFill_Doors",
			"pos": JOINA_WORLD_ORIGIN + Vector3(0.0, 2.70, -26.4),
			"color": Color(1.0, 0.88, 0.68),
			"energy": 2.2,
			"range": 13.0,
		},
	]
	for spec: Dictionary in lobby_specs:
		var l := OmniLight3D.new()
		l.name = str(spec["name"])
		l.position = spec["pos"] as Vector3
		l.light_color = spec["color"] as Color
		l.light_energy = float(spec["energy"])
		l.omni_range = float(spec["range"])
		l.omni_attenuation = 1.35
		l.shadow_enabled = false
		lobby_rig.add_child(l)


# =============================================================================
# HELPERS: CLI, PLAYER, CAMERA, FRAME CAPTURE & SPLIT COMPOSITE
# =============================================================================

func _parse_args() -> Dictionary:
	var shots: Dictionary = {}
	var prune_dist: float = 95.0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			var spec: String = arg.substr(8)
			for part: String in spec.split(","):
				if "-" in part:
					var bounds: PackedStringArray = part.split("-")
					if bounds.size() == 2:
						for s: int in range(int(bounds[0]), int(bounds[1]) + 1):
							shots[s] = true
				elif part.is_valid_int():
					shots[int(part)] = true
		elif arg.begins_with("--prune-dist="):
			prune_dist = float(arg.substr(13))
	if shots.is_empty():
		for s: int in range(1, 5):
			shots[s] = true
	return {"shots": shots, "prune_dist": prune_dist}


func _get_player(scene_root: Node) -> Node3D:
	if scene_root.has_method("get_player_controller"):
		var pc: Variant = scene_root.call("get_player_controller")
		if pc is Node3D and is_instance_valid(pc):
			return pc as Node3D
	if scene_root.has_method("get_freya_node"):
		var fn: Variant = scene_root.call("get_freya_node")
		if fn is Node3D and is_instance_valid(fn):
			return fn as Node3D
	for grp: String in ["players", "player"]:
		var nodes: Array[Node] = get_nodes_in_group(grp)
		for n: Node in nodes:
			if n is Node3D and is_instance_valid(n):
				return n as Node3D
	return null


func _sample_ground(scene_root: Node, x: float, z: float) -> float:
	if scene_root.has_method("get_ground_height"):
		return float(scene_root.call("get_ground_height", x, z))
	return 0.0


func _place_player(player: Node3D, pos: Vector3, yaw_rad: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if player.has_method("teleport_to"):
		player.call("teleport_to", pos, yaw_rad)
	else:
		player.global_position = pos
		player.rotation.y = yaw_rad
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	player.set_physics_process(false)


func _ground_player_feet(player: Node3D, target_ground_y: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var min_y: float = INF
	var stack: Array[Node] = [player]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.visible and mi.mesh != null:
				var aabb: AABB = mi.get_aabb()
				for corner_idx: int in range(8):
					var wp: Vector3 = mi.global_transform * aabb.get_endpoint(corner_idx)
					if wp.y < min_y:
						min_y = wp.y
		for ch: Node in cur.get_children():
			stack.append(ch)
	if is_finite(min_y) and min_y < 1000.0:
		player.global_position.y += (target_ground_y + 0.08 - min_y)


func _aim_camera(cam: Camera3D, cam_pos: Vector3, target: Vector3, fov_deg: float) -> void:
	cam.fov = fov_deg
	cam.global_position = cam_pos
	cam.look_at(target, Vector3.UP)
	cam.current = true


func _aim_hero_portrait(
	cam: Camera3D,
	hero_pos: Vector3,
	hero_yaw: float,
	dist_front: float,
	offset_right: float,
	cam_height: float,
	look_height: float,
	fov_deg: float
) -> void:
	var fwd := Vector3(sin(hero_yaw), 0.0, cos(hero_yaw)).normalized()
	var right := Vector3(fwd.z, 0.0, -fwd.x).normalized()
	var cam_pos: Vector3 = hero_pos + fwd * dist_front + right * offset_right + Vector3(0.0, cam_height, 0.0)
	var target: Vector3 = hero_pos + Vector3(0.0, look_height, 0.0)
	_aim_camera(cam, cam_pos, target, fov_deg)


func _collect_canvas_layers(node: Node) -> Array[CanvasLayer]:
	var result: Array[CanvasLayer] = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is CanvasLayer:
			result.append(cur as CanvasLayer)
		for ch: Node in cur.get_children():
			stack.append(ch)
	return result


func _set_canvas_layers_visible(layers: Array[CanvasLayer], vis: bool) -> void:
	for cl: CanvasLayer in layers:
		if is_instance_valid(cl):
			cl.visible = vis


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _wait_physics_frames(n: int) -> void:
	for _i: int in range(n):
		await physics_frame


func _grab_frame() -> Image:
	await _wait_frames(3)
	var tex: ViewportTexture = root.get_texture()
	if tex == null:
		return null
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return null
	return img


func _capture_shot(filename: String, t0_ms: int) -> bool:
	var img: Image = await _grab_frame()
	if img == null:
		printerr("[V12_QA] Empty viewport image for ", filename)
		return false
	var out_path: String = OUT_DIR.path_join(filename)
	var err: Error = img.save_png(out_path)
	if err != OK:
		printerr("[V12_QA] Failed saving ", out_path, " err=", err)
		return false
	var dt_s: float = float(Time.get_ticks_msec() - t0_ms) / 1000.0
	print("[V12_QA] Saved ", out_path, " (", img.get_width(), "x", img.get_height(), ") in ", snappedf(dt_s, 0.1), "s")
	return true


func _save_split_composite(filename: String, img_left: Image, img_right: Image, t0_ms: int) -> bool:
	if img_left == null or img_right == null:
		printerr("[V12_QA] Missing split frame for ", filename)
		return false
	var w: int = SHOT_SIZE.x
	var h: int = SHOT_SIZE.y
	var half_w: int = w / 2
	var composite := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var src_l: Image = img_left.duplicate() as Image
	var src_r: Image = img_right.duplicate() as Image
	src_l.convert(Image.FORMAT_RGBA8)
	src_r.convert(Image.FORMAT_RGBA8)

	# Crop centered 640x720 from each 1280x720 capture for distortion-free split framing
	var crop_x_l: int = maxi(0, (src_l.get_width() - half_w) / 2)
	var crop_x_r: int = maxi(0, (src_r.get_width() - half_w) / 2)
	var crop_h_l: int = mini(h, src_l.get_height())
	var crop_h_r: int = mini(h, src_r.get_height())
	composite.blit_rect(src_l, Rect2i(crop_x_l, 0, half_w, crop_h_l), Vector2i(0, 0))
	composite.blit_rect(src_r, Rect2i(crop_x_r, 0, half_w, crop_h_r), Vector2i(half_w, 0))

	# Clean 2px vertical seam divider
	var seam_col := Color(0.95, 0.95, 0.95, 1.0)
	for y: int in range(h):
		composite.set_pixel(half_w - 1, y, seam_col)
		composite.set_pixel(half_w, y, seam_col)

	var out_path: String = OUT_DIR.path_join(filename)
	var err: Error = composite.save_png(out_path)
	if err != OK:
		printerr("[V12_QA] Failed saving split composite ", out_path, " err=", err)
		return false
	var dt_s: float = float(Time.get_ticks_msec() - t0_ms) / 1000.0
	print("[V12_QA] Saved ", out_path, " (", composite.get_width(), "x", composite.get_height(), ") in ", snappedf(dt_s, 0.1), "s")
	return true
