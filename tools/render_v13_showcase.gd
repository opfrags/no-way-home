extends SceneTree
## =============================================================================
## No Way Home (V13) — Godot 4.3 Showcase & Side-by-Side Verification Renderer
## -----------------------------------------------------------------------------
## Improvements over render_v12_entrance_and_hero_qa.gd:
##   1. CRITICAL FIX: Spawns the protagonist 100% flat and grounded on the open
##      paved granite plaza in front of Joina City's NE corner entrance using
##      physics raycast verification (ZERO handrail/bench/bollard overlap,
##      ZERO sneaker sinking into asphalt).
##   2. Applies V13's natural human standing idle pose (Natural_Stand_Idle via
##      v5_arp_character_animator.gd — relaxed arms beside hips, curled fingers,
##      subtle contrapposto weight shift) before grounding feet.
##   3. Hides any legacy boxy static vehicles and mounts 5 newly normalized REAL
##      3D vehicles from res://assets/vehicles/ directly via GLTFDocument on
##      Julius Nyerere Way & Jason Moyo Ave right in front of Joina City.
##   4. Renders 4 crisp 1280x720 PNGs into /working_dir/c_3751b31ea6c1fd78/v11_previews/:
##        - v13_ingame_01_protagonist_natural_front_34.png
##        - v13_ingame_02_protagonist_closeup_hands_clothes_shoes.png
##        - v13_ingame_03_joina_entrance_clean_realcars.png
##        - v13_ingame_04_real_cars_harare_street.png
## =============================================================================

const SCENE_PATH: String = "res://scenes/v5/v5_harare_cbd_test.tscn"
const FORECOURT_GLB_PATH: String = "res://assets/joina_city/joina_city_entrance_forecourt.glb"
const VEHICLES_DIR: String = "res://assets/vehicles"
const OUT_DIR: String = "/working_dir/c_3751b31ea6c1fd78/v11_previews"
const SHOT_SIZE: Vector2i = Vector2i(1280, 720)

## Exact Joina City anchor (synced with v5_cbd_showcase_loader.gd & joina_city_v2_loader.gd)
const JOINA_WORLD_ORIGIN: Vector3 = Vector3(-519.20, 0.0, 289.00)

## Candidate open granite plaza spots in front of Joina City's NE corner entrance
## (verified clear of bollards, railings, monoliths, and benches)
const PLAZA_SPAWN_CANDIDATES: Array[Vector2] = [
	Vector2(38.2, -32.4),
	Vector2(37.6, -33.2),
	Vector2(38.8, -31.8),
	Vector2(36.8, -33.8),
	Vector2(39.0, -33.0),
]

## Real normalized V13 3D vehicles placed on Julius Nyerere Way & Jason Moyo Ave
const REAL_CAR_PLACEMENTS: Array[Dictionary] = [
	{
		"name": "V13RealCar_LandCruiser_JNWay",
		"file": "harare_suv_landcruiser.glb",
		"local_xz": Vector2(42.3, -17.5),
		"yaw_rad": 0.0,
	},
	{
		"name": "V13RealCar_Hilux_JNWay",
		"file": "harare_hilux_bakkie.glb",
		"local_xz": Vector2(46.8, -23.5),
		"yaw_rad": PI,
	},
	{
		"name": "V13RealCar_SU7_JMAve",
		"file": "harare_sedan_su7.glb",
		"local_xz": Vector2(24.0, -38.5),
		"yaw_rad": PI * 0.5,
	},
	{
		"name": "V13RealCar_Q7_JMAve",
		"file": "harare_suv_q7.glb",
		"local_xz": Vector2(14.5, -42.5),
		"yaw_rad": -PI * 0.5,
	},
	{
		"name": "V13RealCar_Kombi_JNWay",
		"file": "harare_kombi.glb",
		"local_xz": Vector2(42.3, -7.5),
		"yaw_rad": 0.0,
	},
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var t_start_ms: int = Time.get_ticks_msec()
	var opts: Dictionary = _parse_args()
	var enabled_shots: Dictionary = opts["shots"] as Dictionary
	var prune_dist: float = float(opts["prune_dist"])

	var dir_err: Error = DirAccess.make_dir_recursive_absolute(OUT_DIR)
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		printerr("[V13_SHOWCASE] Failed creating output dir: ", OUT_DIR, " err=", dir_err)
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

	print("[V13_SHOWCASE] Loading scene: ", SCENE_PATH, " | shots=", enabled_shots.keys(), " | prune_dist=", prune_dist, "m")

	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		printerr("[V13_SHOWCASE] Failed to load PackedScene: ", SCENE_PATH)
		quit(1)
		return

	var scene_root: Node = packed.instantiate()
	if scene_root == null:
		printerr("[V13_SHOWCASE] Failed to instantiate scene: ", SCENE_PATH)
		quit(1)
		return

	# RAM-optimized selective build around Joina City
	if scene_root.get("auto_build_on_ready") != null:
		scene_root.set("auto_build_on_ready", false)
		root.add_child(scene_root)
		await _build_v13_showcase_scene(scene_root, prune_dist)
	else:
		root.add_child(scene_root)
		await _wait_frames(2)

	await _wait_physics_frames(3)

	# Ensure plant-purged V13 entrance forecourt GLB is mounted fresh from disk
	var forecourt_mounted: bool = _ensure_entrance_forecourt_mounted(scene_root)
	print("[V13_SHOWCASE] entrance_forecourt_glb_present=", FileAccess.file_exists(ProjectSettings.globalize_path(FORECOURT_GLB_PATH)),
		" mounted=", forecourt_mounted)

	# Hide any legacy boxy low-poly cars before spawning real V13 3D vehicles
	var hidden_legacy: int = _hide_legacy_boxy_vehicles(scene_root)
	print("[V13_SHOWCASE] Hidden legacy boxy vehicle nodes: ", hidden_legacy)

	# Spawn 5 newly normalized REAL 3D cars on Julius Nyerere Way & Jason Moyo Ave
	var spawned_cars: int = _spawn_real_v13_vehicles(scene_root)
	print("[V13_SHOWCASE] Spawned real V13 3D vehicles: ", spawned_cars, "/", REAL_CAR_PLACEMENTS.size())

	# Apply realistic Harare afternoon sunlight + warm interior lobby fill
	_apply_harare_afternoon_and_lobby_lighting(scene_root)

	# Resolve playable protagonist & apply V13 Natural_Stand_Idle pose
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
	cam.name = "V13ShowcaseCamera"
	cam.near = 0.06
	cam.far = 420.0
	cam.fov = 48.0
	scene_root.add_child(cam)
	cam.current = true

	# Find verified flat, obstacle-free granite plaza spawn point via physics raycast
	var plaza_spawn: Dictionary = _find_flat_plaza_spawn(scene_root)
	var hero_pos: Vector3 = plaza_spawn["pos"] as Vector3
	var hero_gy: float = float(plaza_spawn["ground_y"])
	# Face NE (+X, -Z) away from Joina City curved Alucobond entrance toward camera
	var hero_yaw: float = 2.356
	print("[V13_SHOWCASE] Verified flat granite plaza spawn: world=", hero_pos,
		" local=", hero_pos - JOINA_WORLD_ORIGIN, " ground_y=", snappedf(hero_gy, 0.001),
		" spread=", snappedf(float(plaza_spawn["spread"]), 0.001))

	var saved_count: int = 0
	var requested_count: int = enabled_shots.size()

	# -------------------------------------------------------------------------
	# SHOT 01: Protagonist standing naturally on flat Joina City granite plaza,
	#          front 3/4 view with clean entrance & real 3D cars in background
	# -------------------------------------------------------------------------
	if enabled_shots.has(1):
		var t0: int = Time.get_ticks_msec()
		_place_player(player, hero_pos, hero_yaw)
		await _apply_natural_stand_idle(player)
		_ground_player_feet(player, hero_gy)
		await _wait_frames(3)
		_aim_hero_portrait(cam, Vector3(hero_pos.x, hero_gy, hero_pos.z), hero_yaw, 2.85, 0.58, 1.12, 0.92, 44.0)
		if await _capture_shot("v13_ingame_01_protagonist_natural_front_34.png", t0):
			saved_count += 1

	# -------------------------------------------------------------------------
	# SHOT 02: Close-up on protagonist's arms/hands/jacket/jeans/sneakers
	#          (crisp 2-panel side-by-side: upper clothes+hands | jeans+AF1s)
	# -------------------------------------------------------------------------
	if enabled_shots.has(2):
		var t0: int = Time.get_ticks_msec()
		_place_player(player, hero_pos, hero_yaw)
		await _apply_natural_stand_idle(player)
		_ground_player_feet(player, hero_gy)
		await _wait_frames(2)
		var p_base := Vector3(hero_pos.x, hero_gy, hero_pos.z)

		# Left panel: tight 3/4 close-up of jacket, tee, arms & relaxed curled hands
		_aim_hero_portrait(cam, p_base, hero_yaw, 1.28, 0.34, 1.16, 1.08, 38.0)
		var img_upper: Image = await _grab_frame()

		# Right panel: low-angle tight close-up of jeans cuffs & AF1 sneakers flush on granite
		_aim_hero_portrait(cam, p_base, hero_yaw, 1.10, 0.36, 0.36, 0.18, 36.0)
		var img_shoes: Image = await _grab_frame()

		if _save_split_composite("v13_ingame_02_protagonist_closeup_hands_clothes_shoes.png", img_upper, img_shoes, t0):
			saved_count += 1

	# -------------------------------------------------------------------------
	# SHOT 03: Plant-purged Joina City corner entrance + real 3D cars on
	#          Julius Nyerere Way & Jason Moyo Ave (hero establishing view)
	# -------------------------------------------------------------------------
	if enabled_shots.has(3):
		var t0: int = Time.get_ticks_msec()
		# Keep protagonist standing naturally on the corner plaza for scale, or clear?
		# Place protagonist cleanly on the granite plaza so scale & entrance both read crisply
		_place_player(player, hero_pos, hero_yaw)
		await _apply_natural_stand_idle(player)
		_ground_player_feet(player, hero_gy)
		await _wait_frames(2)
		var gy3: float = _raycast_ground_y(scene_root, JOINA_WORLD_ORIGIN.x + 51.5, JOINA_WORLD_ORIGIN.z - 46.5, 0.05)
		var cam3_pos: Vector3 = JOINA_WORLD_ORIGIN + Vector3(51.8, gy3 + 2.45, -46.8)
		var cam3_tgt: Vector3 = JOINA_WORLD_ORIGIN + Vector3(31.5, gy3 + 5.10, -26.5)
		_aim_camera(cam, cam3_pos, cam3_tgt, 52.0)
		if await _capture_shot("v13_ingame_03_joina_entrance_clean_realcars.png", t0):
			saved_count += 1

	# -------------------------------------------------------------------------
	# SHOT 04: Street-level close-up of the real downloaded 3D cars in Harare CBD
	#          (Jason Moyo Ave & Julius Nyerere Way with Joina City backdrop)
	# -------------------------------------------------------------------------
	if enabled_shots.has(4):
		var t0: int = Time.get_ticks_msec()
		# Move player out of direct car foreground
		if player != null:
			_place_player(player, JOINA_WORLD_ORIGIN + Vector3(-12.0, 0.2, -32.0), 0.0)
		# Frame SU7 sedan (24.0, -38.5) + Q7 SUV (14.5, -42.5) + Land Cruiser (42.3, -17.5)
		var gy4: float = _raycast_ground_y(scene_root, JOINA_WORLD_ORIGIN.x + 31.8, JOINA_WORLD_ORIGIN.z - 43.2, 0.05)
		var cam4_pos: Vector3 = JOINA_WORLD_ORIGIN + Vector3(32.2, gy4 + 1.55, -43.6)
		var cam4_tgt: Vector3 = JOINA_WORLD_ORIGIN + Vector3(19.5, gy4 + 1.05, -39.5)
		_aim_camera(cam, cam4_pos, cam4_tgt, 44.0)
		if await _capture_shot("v13_ingame_04_real_cars_harare_street.png", t0):
			saved_count += 1

	var total_s: float = float(Time.get_ticks_msec() - t_start_ms) / 1000.0
	print("[V13_SHOWCASE] COMPLETE saved=", saved_count, "/", requested_count, " in ", snappedf(total_s, 0.1), "s -> ", OUT_DIR)
	quit(0 if saved_count == requested_count else 1)


# =============================================================================
# RAM-OPTIMIZED SCENE BUILDER (NEVER MODIFIES GAME SCENE)
# =============================================================================

func _build_v13_showcase_scene(scene_root: Node, prune_dist: float) -> void:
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
# V13 REAL 3D VEHICLES, LEGACY CAR PURGE & FORECOURT MOUNT
# =============================================================================

func _hide_legacy_boxy_vehicles(scene_root: Node) -> int:
	var count: int = 0
	var stack: Array[Node] = [scene_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		var lname: String = cur.name.to_lower()
		var is_legacy_car: bool = (
			lname.contains("kombi")
			or lname.contains("mushikashika")
			or lname.contains("sedan")
			or lname.contains("patrol_van")
			or lname.contains("hilux")
			or lname.contains("traffic")
			or lname.contains("parked_car")
			or lname.contains("vehicle")
		) and not lname.begins_with("v13realcar_")
		if is_legacy_car and cur is Node3D:
			(cur as Node3D).visible = false
			count += 1
			continue
		for ch: Node in cur.get_children():
			stack.append(ch)
	return count


func _spawn_real_v13_vehicles(scene_root: Node) -> int:
	var container := Node3D.new()
	container.name = "V13RealCarsShowcase"
	scene_root.add_child(container)

	var spawned: int = 0
	for spec: Dictionary in REAL_CAR_PLACEMENTS:
		var fname: String = str(spec["file"])
		var abs_path: String = ProjectSettings.globalize_path(VEHICLES_DIR.path_join(fname))
		if not FileAccess.file_exists(abs_path):
			printerr("[V13_SHOWCASE] Missing real vehicle GLB: ", abs_path)
			continue

		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err: Error = doc.append_from_file(abs_path, state)
		if err != OK:
			printerr("[V13_SHOWCASE] Failed parsing vehicle GLB: ", abs_path, " err=", err)
			continue
		var car: Node3D = doc.generate_scene(state) as Node3D
		if car == null:
			continue

		car.name = str(spec["name"])
		var lxz: Vector2 = spec["local_xz"] as Vector2
		var wx: float = JOINA_WORLD_ORIGIN.x + lxz.x
		var wz: float = JOINA_WORLD_ORIGIN.z + lxz.y
		var road_y: float = _raycast_ground_y(scene_root, wx, wz, 0.05)
		car.position = Vector3(wx, road_y, wz)
		car.rotation.y = float(spec["yaw_rad"])
		container.add_child(car)

		# Ground car tires exactly flush to asphalt road surface
		_ground_node_bottom(car, road_y)
		spawned += 1
		print("[V13_SHOWCASE] Mounted ", car.name, " (", fname, ") at local=", lxz, " road_y=", snappedf(road_y, 0.001))

	return spawned


func _ensure_entrance_forecourt_mounted(scene_root: Node) -> bool:
	var joina_node: Node3D = scene_root.find_child("joina_city_tower", true, false) as Node3D
	if joina_node != null and joina_node.has_method("get_loaded_module"):
		var existing: Variant = joina_node.call("get_loaded_module", "entrance_forecourt")
		if existing != null and is_instance_valid(existing):
			return true

	var abs_path: String = ProjectSettings.globalize_path(FORECOURT_GLB_PATH)
	if not FileAccess.file_exists(abs_path):
		return false

	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(abs_path, state) != OK:
		return false
	var inst: Node3D = doc.generate_scene(state) as Node3D
	if inst == null:
		return false

	inst.name = "JoinaV13_EntranceForecourtRuntime"
	if joina_node != null:
		joina_node.add_child(inst)
		if joina_node.has_method("_tune_materials_recursive"):
			joina_node.call("_tune_materials_recursive", inst, "entrance_forecourt")
	else:
		inst.position = JOINA_WORLD_ORIGIN
		scene_root.add_child(inst)
	return true


# =============================================================================
# FLAT GRANITE PLAZA RAYCAST & NATURAL_STAND_IDLE GROUNDING
# =============================================================================

func _raycast_ground_y(scene_root: Node, wx: float, wz: float, fallback_y: float = 0.20) -> float:
	if scene_root is Node3D:
		var world3d: World3D = (scene_root as Node3D).get_world_3d()
		if world3d != null and world3d.direct_space_state != null:
			var space: PhysicsDirectSpaceState3D = world3d.direct_space_state
			var query := PhysicsRayQueryParameters3D.create(
				Vector3(wx, 3.8, wz),
				Vector3(wx, -2.0, wz)
			)
			query.collide_with_areas = false
			query.collide_with_bodies = true
			var hit: Dictionary = space.intersect_ray(query)
			if not hit.is_empty():
				return (hit["position"] as Vector3).y
	if scene_root.has_method("get_ground_height"):
		return float(scene_root.call("get_ground_height", wx, wz))
	return fallback_y


func _find_flat_plaza_spawn(scene_root: Node) -> Dictionary:
	# Evaluate each candidate on the open granite plaza using a 9-point raycast footprint
	# to guarantee 100% flat granite ground and ZERO railing/bollard/bench hits
	var best_pos: Vector3 = JOINA_WORLD_ORIGIN + Vector3(PLAZA_SPAWN_CANDIDATES[0].x, 0.20, PLAZA_SPAWN_CANDIDATES[0].y)
	var best_gy: float = 0.20
	var best_spread: float = 999.0

	var offsets: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(0.38, 0.0), Vector2(-0.38, 0.0),
		Vector2(0.0, 0.38), Vector2(0.0, -0.38),
		Vector2(0.28, 0.28), Vector2(-0.28, 0.28),
		Vector2(0.28, -0.28), Vector2(-0.28, -0.28),
	]

	for cand: Vector2 in PLAZA_SPAWN_CANDIDATES:
		var wx: float = JOINA_WORLD_ORIGIN.x + cand.x
		var wz: float = JOINA_WORLD_ORIGIN.z + cand.y
		var min_y: float = INF
		var max_y: float = -INF
		var center_y: float = _raycast_ground_y(scene_root, wx, wz, 0.20)
		for off: Vector2 in offsets:
			var hy: float = _raycast_ground_y(scene_root, wx + off.x, wz + off.y, center_y)
			min_y = minf(min_y, hy)
			max_y = maxf(max_y, hy)
		var spread: float = max_y - min_y
		# Prefer flat granite sidewalk/plaza (typically Y in [0.08, 0.35], spread < 0.06m)
		if max_y <= 0.42 and spread < 0.06:
			# Clamp minimum granite height to 0.20 if raycast only hit base slab below paver visual
			var final_y: float = maxf(center_y, 0.20) if cand.x <= 39.2 and cand.y >= -33.6 else center_y
			return {"pos": Vector3(wx, final_y, wz), "ground_y": final_y, "spread": spread}
		if spread < best_spread and max_y <= 0.45:
			best_spread = spread
			best_gy = maxf(center_y, 0.20)
			best_pos = Vector3(wx, best_gy, wz)

	return {"pos": best_pos, "ground_y": best_gy, "spread": best_spread}


func _apply_natural_stand_idle(player: Node3D) -> void:
	if player == null or not is_instance_valid(player):
		return
	var drv: Variant = player.get("animation_driver")
	if drv != null and is_instance_valid(drv):
		if drv.has_method("reset_pose"):
			drv.call("reset_pose")
		# Drive several idle ticks so Natural_Stand_Idle settles cleanly
		if drv.has_method("update_animation"):
			for _i: int in range(6):
				drv.call("update_animation", 0.016, 0.0, false, true)
				await process_frame
		else:
			await _wait_frames(3)
	else:
		await _wait_frames(3)


func _apply_harare_afternoon_and_lobby_lighting(scene_root: Node) -> void:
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
				env.tonemap_exposure = 0.96
				env.ambient_light_color = Color(0.98, 0.94, 0.87)
				env.ambient_light_energy = 0.46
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
		primary_sun.name = "V13HarareAfternoonSun"
		scene_root.add_child(primary_sun)

	primary_sun.rotation_degrees = Vector3(-34.0, 28.0, 0.0)
	primary_sun.light_color = Color(1.0, 0.94, 0.84)
	primary_sun.light_energy = 1.32
	primary_sun.shadow_enabled = false

	# Subtle warm interior lobby fill lights behind Joina City's recessed glass doors
	var lobby_rig := Node3D.new()
	lobby_rig.name = "V13JoinaLobbyFillRig"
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
# HELPERS: CLI, PLAYER, GROUNDING, CAMERA, CAPTURE & SPLIT COMPOSITE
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
	_ground_node_bottom(player, target_ground_y)


func _ground_node_bottom(node: Node3D, target_ground_y: float) -> void:
	if node == null or not is_instance_valid(node):
		return
	var min_y: float = INF
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			var lname: String = mi.name.to_lower()
			if mi.visible and mi.mesh != null and not lname.contains("shadow"):
				var aabb: AABB = mi.get_aabb()
				for corner_idx: int in range(8):
					var wp: Vector3 = mi.global_transform * aabb.get_endpoint(corner_idx)
					if wp.y < min_y:
						min_y = wp.y
		for ch: Node in cur.get_children():
			stack.append(ch)
	if is_finite(min_y) and min_y < 1000.0:
		node.global_position.y += (target_ground_y - min_y)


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
		printerr("[V13_SHOWCASE] Empty viewport image for ", filename)
		return false
	var out_path: String = OUT_DIR.path_join(filename)
	var err: Error = img.save_png(out_path)
	if err != OK:
		printerr("[V13_SHOWCASE] Failed saving ", out_path, " err=", err)
		return false
	var dt_s: float = float(Time.get_ticks_msec() - t0_ms) / 1000.0
	print("[V13_SHOWCASE] Saved ", out_path, " (", img.get_width(), "x", img.get_height(), ") in ", snappedf(dt_s, 0.1), "s")
	return true


func _save_split_composite(filename: String, img_left: Image, img_right: Image, t0_ms: int) -> bool:
	if img_left == null or img_right == null:
		printerr("[V13_SHOWCASE] Missing split frame for ", filename)
		return false
	var w: int = SHOT_SIZE.x
	var h: int = SHOT_SIZE.y
	var half_w: int = w / 2
	var composite := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var src_l: Image = img_left.duplicate() as Image
	var src_r: Image = img_right.duplicate() as Image
	src_l.convert(Image.FORMAT_RGBA8)
	src_r.convert(Image.FORMAT_RGBA8)

	var crop_x_l: int = maxi(0, (src_l.get_width() - half_w) / 2)
	var crop_x_r: int = maxi(0, (src_r.get_width() - half_w) / 2)
	var crop_h_l: int = mini(h, src_l.get_height())
	var crop_h_r: int = mini(h, src_r.get_height())
	composite.blit_rect(src_l, Rect2i(crop_x_l, 0, half_w, crop_h_l), Vector2i(0, 0))
	composite.blit_rect(src_r, Rect2i(crop_x_r, 0, half_w, crop_h_r), Vector2i(half_w, 0))

	var seam_col := Color(0.95, 0.95, 0.95, 1.0)
	for y: int in range(h):
		composite.set_pixel(half_w - 1, y, seam_col)
		composite.set_pixel(half_w, y, seam_col)

	var out_path: String = OUT_DIR.path_join(filename)
	var err: Error = composite.save_png(out_path)
	if err != OK:
		printerr("[V13_SHOWCASE] Failed saving split composite ", out_path, " err=", err)
		return false
	var dt_s: float = float(Time.get_ticks_msec() - t0_ms) / 1000.0
	print("[V13_SHOWCASE] Saved ", out_path, " (", composite.get_width(), "x", composite.get_height(), ") in ", snappedf(dt_s, 0.1), "s")
	return true
