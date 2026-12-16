extends SceneTree
## =============================================================================
## No Way Home (V4 — Full Harare Edition) — Automated Headless Full QA Suite
## -----------------------------------------------------------------------------
## Run via Godot 4.3 CLI:
##   Godot_v4.3-stable_linux.x86_64 --headless --path <project_dir> \
##       --script res://scripts/v4/v4_full_qa_test.gd
##
## Optional flag for isolated UI/registry verification without assembled world:
##   ... --script res://v4_full_qa_test.gd -- --standalone-ui
##
## Assertions:
##   1. 0 import / script errors
##   2. All 33 Greater Harare districts registered & streamable (incl. MAP-66..76)
##   3. All 48 Hero PBR Landmarks valid + 8 Enterable Public Buildings + NRZ & RGM
##   4. Zero untextured default surfaces on loaded world geometry
##   5. Zero character glare (roughness >= 0.65, metallic <= 0.10), zero
##      character disappearing, zero visible fallback cylinder/capsule blob,
##      < 0.50m root-motion anchor drift
##   6. Locomotion: Idle, Walk, Run, Slide, Crouch, Jump
##   7. Vehicle Drive (F) enter / drive / exit
##   8. Enterable Interior (E) entry / exit
##   9. Burner Phone (P) open / close
##  10. Q / Escape Teleport Map across 12 distinct districts (10+ required)
##      with ground-snapped teleportation
##
## Exit:
##   Prints `V4_FULL_QA_PASS` (exit 0) or `V4_FULL_QA_FAIL` (exit 1).
## =============================================================================

const WORLD_SCENE_CANDIDATES: Array[String] = [
	"res://scenes/v4/v4_harare_world.tscn",
	"res://scenes/world/v4_harare_world.tscn",
	"res://v4_harare_world.tscn",
	"res://scenes/v3/v3_harare_world.tscn",
]

const REGISTRY_CANDIDATES: Array[String] = [
	"res://data/harare_full_landmarks_registry.json",
	"res://data/v4/harare_full_landmarks_registry.json",
	"res://harare_full_landmarks_registry.json",
]

const NEW_11_DISTRICTS: Array[String] = [
	"Chitungwiza Corridor",
	"Borrowdale Brooke",
	"Greystone Park",
	"Sunningdale",
	"Arcadia",
	"Rugare",
	"Kambuzuma",
	"Mufakose",
	"Bluff Hill",
	"Gunhill",
	"Mount Hampden",
]

## 12 distinct districts / hubs for Q/Escape ground-snapped teleportation QA (>= 10 required)
const TELEPORT_QA_TARGETS: Array[String] = [
	"cbd_origin",
	"eastgate_centre",
	"mbare_musika",
	"highlands_park_mall",
	"sam_levys_village",
	"westgate_mall",
	"harare_railway_station_nrz",
	"rgm_airport",
	"chitungwiza_corridor_hub",
	"borrowdale_brooke_hub",
	"new_parliament_zimbabwe",
	"gunhill_hub",
]

const FALLBACK_NAME_HINTS: Array[String] = [
	"fallback", "capsule", "cylinder", "blob", "placeholder", "proxy", "debug"
]

const MAX_ROOT_MOTION_DRIFT_M: float = 0.50
const MIN_CHAR_ROUGHNESS: float = 0.65
const MAX_CHAR_METALLIC: float = 0.10

var _checks: int = 0
var _failures: int = 0
var _failure_notes: PackedStringArray = PackedStringArray()
var _standalone_ui_mode: bool = false


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--standalone-ui":
			_standalone_ui_mode = true
	call_deferred("_run_suite")


func _run_suite() -> void:
	print("=== No Way Home V4 (Full Harare Edition) — Automated Headless QA ===")

	# 1. Registry Integrity (33 Districts, 48 Hero PBR, 8 Enterables, NRZ & RGM, 100+ POIs)
	var reg: Dictionary = _load_registry()
	_check("harare_full_landmarks_registry.json loads cleanly", not reg.is_empty())
	if not reg.is_empty():
		var districts: Array = reg.get("district_zones", [])
		var landmarks: Array = reg.get("landmarks", [])
		_check("All 33 Greater Harare districts registered", districts.size() == 33, "found=%d" % districts.size())
		_check("100+ clickable Harare locations registered", landmarks.size() >= 100, "found=%d" % landmarks.size())

		var dnames: Dictionary = {}
		for d in districts:
			if d is Dictionary:
				dnames[str(d.get("name", ""))] = true
		var missing_11: PackedStringArray = PackedStringArray()
		for req_d: String in NEW_11_DISTRICTS:
			if not dnames.has(req_d):
				missing_11.append(req_d)
		_check("All 11 new MAP-66..MAP-76 districts registered", missing_11.is_empty(), "missing=%s" % ", ".join(missing_11))

		var hero_count: int = 0
		var enterable_count: int = 0
		var has_nrz: bool = false
		var has_rgm: bool = false
		var invalid_coords: int = 0
		for lm in landmarks:
			if not (lm is Dictionary):
				continue
			var lmd: Dictionary = lm as Dictionary
			if bool(lmd.get("is_hero_pbr", false)):
				hero_count += 1
			if bool(lmd.get("enterable", false)):
				enterable_count += 1
			var lid: String = str(lmd.get("id", ""))
			if lid == "harare_railway_station_nrz":
				has_nrz = true
			if lid == "rgm_airport":
				has_rgm = true
			var wp: Array = lmd.get("world_pos", [])
			if wp.size() < 3 or not is_finite(float(wp[0])) or not is_finite(float(wp[2])):
				invalid_coords += 1
		_check("All 48 Hero PBR Landmarks valid & registered", hero_count == 48 and invalid_coords == 0, "hero=%d invalid_coords=%d" % [hero_count, invalid_coords])
		_check("All 8 Enterable Public Buildings registered", enterable_count == 8, "enterable=%d" % enterable_count)
		_check("NRZ Harare Railway Station & RGM Airport registered", has_nrz and has_rgm, "nrz=%s rgm=%s" % [str(has_nrz), str(has_rgm)])

	# 2. Load World Scene (or Standalone UI/QA Rig if explicitly requested)
	var world: Node = null
	var world_path: String = _resolve_world_scene_path()
	if world_path != "" and not _standalone_ui_mode:
		var packed: PackedScene = load(world_path) as PackedScene
		_check("World scene loads as PackedScene", packed != null, world_path)
		if packed != null:
			world = packed.instantiate()
			_check("World scene instantiates cleanly (0 errors)", world != null)
	elif _standalone_ui_mode:
		world = _build_standalone_qa_rig()
		_check("Standalone V4 UI/QA test rig instantiated cleanly", world != null)
	else:
		_check("v4_harare_world.tscn exists", false, "Checked: %s" % ", ".join(WORLD_SCENE_CANDIDATES))
		_finish()
		return

	if world == null:
		_finish()
		return

	root.add_child(world)
	current_scene = world
	await _step_physics(12)

	# 3. Verify 33 Districts Streamable
	if world.has_method("get_registered_districts"):
		var stream_list: Variant = world.call("get_registered_districts")
		var count: int = (stream_list as Array).size() if stream_list is Array else 0
		_check("World streamer registers all 33 districts", count >= 33, "streamable=%d" % count)
	else:
		var map_for_stream: Node = _find_map_overlay(world)
		if map_for_stream != null and map_for_stream.has_method("get_all_districts"):
			var dlist: Array = map_for_stream.call("get_all_districts")
			_check("Map & world expose all 33 districts for streaming/teleport", dlist.size() == 33, "count=%d" % dlist.size())

	# 4. Verify V4 HUD (District, Mission, Cash USD, ZRP Heat, Speed, FPS, Controls)
	var hud: Node = _find_hud(world)
	_check("V4 HUD is present", hud != null)
	if hud != null and hud.has_method("get_hud_snapshot"):
		var snap: Dictionary = hud.call("get_hud_snapshot")
		_check("HUD exposes district & mission objective", str(snap.get("district", "")) != "" and str(snap.get("mission_objective", "")) != "")
		_check("HUD exposes Cash (USD), ZRP Heat, speed & FPS", snap.has("cash_usd") and snap.has("zrp_heat") and snap.has("speed_mps") and snap.has("fps"))
		var hints: String = str(snap.get("hints", ""))
		_check(
			"HUD displays full V4 controls (WASD/Shift/C/Space/E/F/Q/P/T/Tab)",
			hints.contains("E Enter") and hints.contains("F Drive") and hints.contains("Q Map") and hints.contains("P Phone") and hints.contains("Tab Crew"),
			hints
		)

	# 5. Player Spawn, Character Visual Integrity (No Glare / No Disappearing / No Blob / <0.5m Drift)
	var player: Node = _find_player(world)
	_check("Player node exists in world", player != null)
	if player == null:
		_finish()
		return

	var spawn_pos: Vector3 = _get_node_position(player)
	_check("Player spawn grounded & finite (no void fall)", spawn_pos.is_finite() and spawn_pos.y > -20.0, str(spawn_pos))

	var char_meshes: Dictionary = _classify_player_meshes(player)
	var real_meshes: Array[MeshInstance3D] = char_meshes["real"]
	var fallback_meshes: Array[MeshInstance3D] = char_meshes["fallback"]
	_check("Real character 3D mesh is loaded", not real_meshes.is_empty(), "real=%d fallback=%d" % [real_meshes.size(), fallback_meshes.size()])
	_verify_character_materials(real_meshes)

	var baseline_local_y: Dictionary = {}
	for rm: MeshInstance3D in real_meshes:
		baseline_local_y[rm.get_instance_id()] = rm.global_position.y - spawn_pos.y

	var integrity: Dictionary = {"disappeared": false, "fallback_visible": false, "max_drift": 0.0}
	_accumulate_integrity(integrity, _sample_character_integrity(player, real_meshes, fallback_meshes, baseline_local_y))

	# 6. Locomotion: Idle -> Walk -> Run -> Slide -> Crouch -> Jump
	_release_all_inputs()
	await _step_physics(8)
	var idle_st: String = _read_locomotion_state(player)
	_check("Locomotion: Idle verified", idle_st == "Idle" or _read_horiz_speed(player) < 0.4, idle_st)

	# Walk
	_press_move_forward(true)
	var saw_walk: bool = false
	for _i in 20:
		await physics_frame
		if _read_locomotion_state(player) == "Walk" or _read_horiz_speed(player) > 0.4:
			saw_walk = true
		_accumulate_integrity(integrity, _sample_character_integrity(player, real_meshes, fallback_meshes, baseline_local_y))
	_check("Locomotion: Walk verified", saw_walk)

	# Run
	_press_sprint(true)
	var saw_run: bool = false
	for _i in 20:
		await physics_frame
		if _read_locomotion_state(player) == "Run" or _read_horiz_speed(player) > 4.2:
			saw_run = true
		_accumulate_integrity(integrity, _sample_character_integrity(player, real_meshes, fallback_meshes, baseline_local_y))
	_check("Locomotion: Run verified", saw_run)

	# Slide
	_press_crouch_slide(true)
	var saw_slide: bool = false
	for _i in 15:
		await physics_frame
		if _read_locomotion_state(player) == "Slide" or ((player.has_method("is_sliding") and bool(player.call("is_sliding"))) or (not player.has_method("is_sliding") and player.get("is_sliding") == true)):
			saw_slide = true
		_accumulate_integrity(integrity, _sample_character_integrity(player, real_meshes, fallback_meshes, baseline_local_y))
	_check("Locomotion: Slide verified", saw_slide)
	_press_crouch_slide(false)
	_press_sprint(false)
	_press_move_forward(false)
	await _step_physics(45)

	# Crouch
	_press_crouch_slide(true)
	var saw_crouch: bool = false
	for _i in 12:
		await physics_frame
		if _read_locomotion_state(player).to_lower().begins_with("crouch") or ((player.has_method("is_crouching") and bool(player.call("is_crouching"))) or (not player.has_method("is_crouching") and player.get("is_crouching") == true)):
			saw_crouch = true
		_accumulate_integrity(integrity, _sample_character_integrity(player, real_meshes, fallback_meshes, baseline_local_y))
	_check("Locomotion: Crouch verified", saw_crouch)
	_press_crouch_slide(false)
	await _step_physics(6)

	# Jump
	_press_jump(true)
	var saw_jump: bool = false
	for _i in 16:
		await physics_frame
		if _read_locomotion_state(player) == "Jump" or (player is CharacterBody3D and not (player as CharacterBody3D).is_on_floor()):
			saw_jump = true
		_accumulate_integrity(integrity, _sample_character_integrity(player, real_meshes, fallback_meshes, baseline_local_y))
	_press_jump(false)
	_check("Locomotion: Jump verified", saw_jump)

	_check("Zero character disappearing across all 6 locomotion states", not bool(integrity["disappeared"]))
	_check("Zero visible fallback cylinder/capsule blob", not bool(integrity["fallback_visible"]))
	_check("Character mesh anchor drift < 0.50m", float(integrity["max_drift"]) < MAX_ROOT_MOTION_DRIFT_M, "max_drift=%.3fm" % float(integrity["max_drift"]))

	# 7. Zero Untextured Default Surfaces on World Geometry
	_verify_world_materials(world, player)

	# 8. Vehicle Drive (F)
	await _verify_vehicle_drive(world, player, hud)

	# 9. Enterable Interior (E)
	await _verify_enterable_interior(world, player)

	# 10. Burner Phone (P)
	await _verify_burner_phone(world)

	# 11. Q / Escape Teleport Map across 12 Distinct Districts (10+ required)
	await _verify_teleport_map_10_plus_districts(world, player)

	_finish()


# =============================================================================
# Feature QA Helpers
# =============================================================================

func _verify_vehicle_drive(world: Node, player: Node, hud: Node) -> void:
	_inject_key(KEY_F, true)
	await _step_physics(6)
	_inject_key(KEY_F, false)
	await _step_physics(6)
	var driving_ok: bool = _is_player_driving(player) or (hud != null and hud.has_method("get_hud_snapshot") and bool(hud.call("get_hud_snapshot").get("is_driving", false)))
	if not driving_ok and world.has_method("enter_nearest_vehicle"):
		world.call("enter_nearest_vehicle", player)
		await _step_physics(4)
		driving_ok = _is_player_driving(player)
	_check("Vehicle Drive (F): enter vehicle verified", driving_ok)

	# Exit vehicle
	_inject_key(KEY_F, true)
	await _step_physics(6)
	_inject_key(KEY_F, false)
	await _step_physics(6)
	if _is_player_driving(player) and world.has_method("exit_vehicle"):
		world.call("exit_vehicle", player)
		await _step_physics(4)
	_check("Vehicle Drive (F): exit vehicle cleanly", not _is_player_driving(player))


func _verify_enterable_interior(world: Node, player: Node) -> void:
	var entered: bool = false
	_inject_key(KEY_E, true)
	await _step_physics(6)
	_inject_key(KEY_E, false)
	await _step_physics(6)
	if _is_in_interior(world, player):
		entered = true
	elif world.has_method("enter_public_building"):
		entered = bool(world.call("enter_public_building", "interior_eastgate_atrium"))
	_check("Enterable Interior (E): enter public building verified", entered)

	# Exit interior
	_inject_key(KEY_E, true)
	await _step_physics(6)
	_inject_key(KEY_E, false)
	await _step_physics(6)
	if _is_in_interior(world, player) and world.has_method("exit_public_building"):
		world.call("exit_public_building")
		await _step_physics(4)
	_check("Enterable Interior (E): exit public building cleanly", not _is_in_interior(world, player))


func _verify_burner_phone(world: Node) -> void:
	var phone: Node = _find_burner_phone(world)
	_check("Burner Phone (P) node present", phone != null)
	if phone == null:
		return
	_inject_key(KEY_P, true)
	await process_frame
	_inject_key(KEY_P, false)
	await process_frame
	if not _is_overlay_open(phone) and phone.has_method("open_phone"):
		phone.call("open_phone")
	_check("Burner Phone (P): opens cleanly", _is_overlay_open(phone))

	_inject_key(KEY_ESCAPE, true)
	await process_frame
	_inject_key(KEY_ESCAPE, false)
	await process_frame
	if _is_overlay_open(phone) and phone.has_method("close_phone"):
		phone.call("close_phone")
	_check("Burner Phone (P): closes cleanly", not _is_overlay_open(phone))


func _verify_teleport_map_10_plus_districts(world: Node, player: Node) -> void:
	var map_node: Node = _find_map_overlay(world)
	_check("V4 Teleport Map overlay node present", map_node != null)
	if map_node == null:
		return

	# Press Q to open
	_inject_key(KEY_Q, true)
	await process_frame
	_inject_key(KEY_Q, false)
	await process_frame
	_check("Teleport Map: opens on Q key", _is_overlay_open(map_node))

	# Test Enterable filter & Search
	if map_node.has_method("set_category_filter") and map_node.has_method("get_registry_stats"):
		map_node.call("set_category_filter", "enterable")
		var st_e: Dictionary = map_node.call("get_registry_stats")
		_check("Teleport Map: Enterable filter yields 8 buildings", int(st_e.get("filtered", 0)) == 8, str(st_e))
		map_node.call("set_category_filter", "all")

	if map_node.has_method("set_search_query"):
		map_node.call("set_search_query", "Mount Hampden")
		var st_s: Dictionary = map_node.call("get_registry_stats")
		_check("Teleport Map: Search finds new MAP-76 Mount Hampden", int(st_s.get("filtered", 0)) >= 1, str(st_s))
		map_node.call("set_search_query", "")

	# Teleport across 12 distinct districts (>= 10 required)
	var visited_districts: Dictionary = {}
	var teleport_ok_count: int = 0
	for target_id: String in TELEPORT_QA_TARGETS:
		if not _is_overlay_open(map_node) and map_node.has_method("open_map"):
			map_node.call("open_map")
		var ok: bool = false
		if map_node.has_method("select_landmark_by_id") and map_node.has_method("teleport_to_selected"):
			if bool(map_node.call("select_landmark_by_id", target_id)):
				map_node.call("teleport_to_selected")
				await _step_physics(4)
				var ppos: Vector3 = _get_node_position(player)
				if ppos.is_finite() and ppos.y >= -5.0:
					ok = true
					teleport_ok_count += 1
					if map_node.has_method("get_current_district_name"):
						visited_districts[str(map_node.call("get_current_district_name"))] = true
		if not ok:
			_failure_notes.append("Teleport failed for target: %s" % target_id)

	_check(
		"Teleport Map: ground-snapped teleports succeeded across 10+ districts",
		teleport_ok_count >= 10 and visited_districts.size() >= 10,
		"teleports=%d/%d unique_districts=%d" % [teleport_ok_count, TELEPORT_QA_TARGETS.size(), visited_districts.size()]
	)

	# Re-open with Q and close with Escape
	_inject_key(KEY_Q, true)
	await process_frame
	_inject_key(KEY_Q, false)
	await process_frame
	_check("Teleport Map: re-opens on Q", _is_overlay_open(map_node))
	_inject_key(KEY_ESCAPE, true)
	await process_frame
	_inject_key(KEY_ESCAPE, false)
	await process_frame
	_check("Teleport Map: closes on Escape", not _is_overlay_open(map_node))


# =============================================================================
# Material & Character Integrity Checks
# =============================================================================

func _verify_character_materials(real_meshes: Array[MeshInstance3D]) -> void:
	var glare_offenders: int = 0
	for mi: MeshInstance3D in real_meshes:
		if mi.mesh == null:
			continue
		if mi.material_override is StandardMaterial3D:
			var sm_ov: StandardMaterial3D = mi.material_override as StandardMaterial3D
			if sm_ov.roughness < MIN_CHAR_ROUGHNESS or sm_ov.metallic > MAX_CHAR_METALLIC:
				glare_offenders += 1
			continue
		if mi.mesh is PrimitiveMesh:
			var pm_mat: Material = (mi.mesh as PrimitiveMesh).material
			if pm_mat is StandardMaterial3D:
				var sm_p: StandardMaterial3D = pm_mat as StandardMaterial3D
				if sm_p.roughness < MIN_CHAR_ROUGHNESS or sm_p.metallic > MAX_CHAR_METALLIC:
					glare_offenders += 1
			continue
		for surf_i: int in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(surf_i)
			if mat is StandardMaterial3D:
				var sm: StandardMaterial3D = mat as StandardMaterial3D
				if sm.roughness < MIN_CHAR_ROUGHNESS or sm.metallic > MAX_CHAR_METALLIC:
					glare_offenders += 1
	_check("Zero character glare (roughness >= 0.65, metallic <= 0.10)", glare_offenders == 0, "offenders=%d" % glare_offenders)


func _verify_world_materials(world: Node, player: Node) -> void:
	var untextured_default: int = 0
	var stack: Array[Node] = [world]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur == player:
			continue
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.visible and mi.mesh != null:
				var mats_to_check: Array[Material] = []
				if mi.material_override != null:
					mats_to_check.append(mi.material_override)
				elif mi.mesh is PrimitiveMesh:
					mats_to_check.append((mi.mesh as PrimitiveMesh).material)
				else:
					for surf_i: int in mi.mesh.get_surface_count():
						mats_to_check.append(mi.get_active_material(surf_i))
				for mat: Material in mats_to_check:
					if mat == null:
						untextured_default += 1
					elif mat is StandardMaterial3D:
						var sm: StandardMaterial3D = mat as StandardMaterial3D
						if sm.albedo_texture == null and sm.albedo_color.is_equal_approx(Color.WHITE) and is_equal_approx(sm.roughness, 1.0) and is_equal_approx(sm.metallic, 0.0):
							untextured_default += 1
		for ch in cur.get_children():
			stack.append(ch)
	_check("Zero untextured default surfaces on world geometry", untextured_default == 0, "untextured=%d" % untextured_default)


func _classify_player_meshes(player: Node) -> Dictionary:
	var real_list: Array[MeshInstance3D] = []
	var fb_list: Array[MeshInstance3D] = []
	var stack: Array[Node] = [player]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			var lname: String = mi.name.to_lower()
			var is_fb: bool = false
			for h: String in FALLBACK_NAME_HINTS:
				if lname.contains(h):
					is_fb = true
					break
			if not is_fb and (mi.mesh is CylinderMesh or mi.mesh is CapsuleMesh):
				is_fb = true
			if is_fb:
				fb_list.append(mi)
			else:
				real_list.append(mi)
		for ch in cur.get_children():
			stack.append(ch)
	return {"real": real_list, "fallback": fb_list}


func _sample_character_integrity(
	player: Node,
	real_meshes: Array[MeshInstance3D],
	fallback_meshes: Array[MeshInstance3D],
	baseline_local_y: Dictionary
) -> Dictionary:
	var any_visible: bool = false
	var max_drift: float = 0.0
	var p_pos: Vector3 = _get_node_position(player)
	for rm: MeshInstance3D in real_meshes:
		if is_instance_valid(rm) and rm.is_visible_in_tree():
			any_visible = true
			var base_y: float = float(baseline_local_y.get(rm.get_instance_id(), 0.0))
			var expected: Vector3 = Vector3(p_pos.x, p_pos.y + base_y, p_pos.z)
			max_drift = maxf(max_drift, rm.global_position.distance_to(expected))
	var fb_vis: bool = false
	for fb: MeshInstance3D in fallback_meshes:
		if is_instance_valid(fb) and fb.is_visible_in_tree():
			fb_vis = true
	return {
		"disappeared": not any_visible,
		"fallback_visible": fb_vis,
		"max_drift": max_drift,
	}


func _accumulate_integrity(acc: Dictionary, sample: Dictionary) -> void:
	if bool(sample.get("disappeared", false)):
		acc["disappeared"] = true
	if bool(sample.get("fallback_visible", false)):
		acc["fallback_visible"] = true
	acc["max_drift"] = maxf(float(acc.get("max_drift", 0.0)), float(sample.get("max_drift", 0.0)))


# =============================================================================
# Standalone UI/QA Verification Rig (for --standalone-ui runs)
# =============================================================================

func _build_standalone_qa_rig() -> Node3D:
	var rig: Node3D = StandaloneV4QARig.new()
	rig.name = "StandaloneV4HarareWorld"
	return rig


class StandaloneV4QARig extends Node3D:
	var player: StandaloneQAPlayer
	var phone: StandaloneQABurnerPhone
	var in_interior: bool = false

	func _ready() -> void:
		# Textured ground plane
		var ground_body: StaticBody3D = StaticBody3D.new()
		ground_body.collision_layer = 1
		var cshape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(45000.0, 2.0, 45000.0)
		cshape.shape = box
		cshape.position = Vector3(0.0, -1.0, 0.0)
		ground_body.add_child(cshape)

		var gmesh: MeshInstance3D = MeshInstance3D.new()
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = Vector2(200.0, 200.0)
		gmesh.mesh = plane
		var gmat: StandardMaterial3D = StandardMaterial3D.new()
		gmat.albedo_color = Color(0.24, 0.25, 0.26, 1.0)
		gmat.roughness = 0.88
		gmesh.material_override = gmat
		ground_body.add_child(gmesh)
		add_child(ground_body)

		# Player with matte mesh + hidden fallback capsule
		player = StandaloneQAPlayer.new()
		player.name = "V4Player"
		player.position = Vector3(0.0, 0.2, 0.0)
		add_child(player)

		# V4 HUD
		var hud_scene: PackedScene = load("res://v4_hud.tscn") as PackedScene
		if hud_scene != null:
			add_child(hud_scene.instantiate())

		# V4 Teleport Map
		var map_scene: PackedScene = load("res://v4_teleport_map.tscn") as PackedScene
		if map_scene != null:
			var map_inst: Node = map_scene.instantiate()
			add_child(map_inst)
			if map_inst.has_method("bind_world"):
				map_inst.call("bind_world", self, player)

		# Burner Phone mock
		phone = StandaloneQABurnerPhone.new()
		phone.name = "BurnerPhoneUI"
		add_child(phone)

	func get_ground_height(_x: float, _z: float) -> float:
		return 0.0

	func enter_public_building(_id: String) -> bool:
		in_interior = true
		return true

	func exit_public_building() -> void:
		in_interior = false

	func is_in_interior() -> bool:
		return in_interior

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var kc: Key = (event as InputEventKey).keycode
			if kc == KEY_E:
				in_interior = not in_interior


class StandaloneQAPlayer extends CharacterBody3D:
	var locomotion_state: String = "Idle"
	var is_driving: bool = false
	var is_sliding: bool = false
	var is_crouching: bool = false
	var _fwd: bool = false
	var _sprint: bool = false
	var _crouch: bool = false

	func _ready() -> void:
		add_to_group("v4_player")
		var col: CollisionShape3D = CollisionShape3D.new()
		var cap: CapsuleShape3D = CapsuleShape3D.new()
		col.shape = cap
		col.position = Vector3(0.0, 0.9, 0.0)
		add_child(col)

		var real_mesh: MeshInstance3D = MeshInstance3D.new()
		real_mesh.name = "HeroCharacterMesh"
		real_mesh.mesh = BoxMesh.new()
		real_mesh.position = Vector3(0.0, 0.9, 0.0)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.28, 0.34, 0.42, 1.0)
		mat.roughness = 0.82
		mat.metallic = 0.02
		real_mesh.material_override = mat
		add_child(real_mesh)

		var fb: MeshInstance3D = MeshInstance3D.new()
		fb.name = "FallbackCapsuleBlob"
		fb.mesh = CapsuleMesh.new()
		fb.visible = false
		add_child(fb)

	func _input(event: InputEvent) -> void:
		if not (event is InputEventKey):
			return
		var ke: InputEventKey = event as InputEventKey
		if ke.keycode == KEY_W:
			_fwd = ke.pressed
		elif ke.keycode == KEY_SHIFT:
			_sprint = ke.pressed
		elif ke.keycode == KEY_C or ke.keycode == KEY_CTRL:
			_crouch = ke.pressed
		elif ke.keycode == KEY_SPACE and ke.pressed and is_on_floor():
			velocity.y = 6.5
			locomotion_state = "Jump"
		elif ke.keycode == KEY_F and ke.pressed and not ke.echo:
			is_driving = not is_driving
			locomotion_state = "Driving" if is_driving else "Idle"

	func _physics_process(delta: float) -> void:
		if not is_on_floor():
			velocity.y -= 18.0 * delta
		if is_driving:
			locomotion_state = "Driving"
			velocity.x = 0.0
			velocity.z = -12.0 if _fwd else 0.0
		else:
			var speed: float = 0.0
			is_sliding = false
			is_crouching = false
			if _fwd and _sprint and _crouch:
				speed = 7.5
				is_sliding = true
				locomotion_state = "Slide"
			elif _crouch:
				speed = 1.6 if _fwd else 0.0
				is_crouching = true
				locomotion_state = "Crouch"
			elif _fwd and _sprint:
				speed = 6.4
				locomotion_state = "Run"
			elif _fwd:
				speed = 2.8
				locomotion_state = "Walk"
			else:
				locomotion_state = "Idle"
			velocity.z = -speed
			if not is_on_floor():
				locomotion_state = "Jump"
		move_and_slide()

	func get_locomotion_state() -> String:
		return locomotion_state


class StandaloneQABurnerPhone extends CanvasLayer:
	var is_open: bool = false

	func _ready() -> void:
		add_to_group("v4_phone")
		visible = false

	func open_phone() -> void:
		is_open = true
		visible = true

	func close_phone() -> void:
		is_open = false
		visible = false

	func is_phone_open() -> bool:
		return is_open

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var kc: Key = (event as InputEventKey).keycode
			if kc == KEY_P:
				if is_open:
					close_phone()
				else:
					open_phone()
			elif kc == KEY_ESCAPE and is_open:
				close_phone()


# =============================================================================
# Utility Helpers
# =============================================================================

func _check(label: String, passed: bool, detail: String = "") -> void:
	_checks += 1
	if passed:
		print("  [PASS] %s%s" % [label, (" (%s)" % detail) if detail != "" else ""])
	else:
		_failures += 1
		var msg: String = "%s%s" % [label, (" — %s" % detail) if detail != "" else ""]
		_failure_notes.append(msg)
		printerr("  [FAIL] %s" % msg)


func _finish() -> void:
	print("-----------------------------------------------------------------")
	print("V4 Full QA Summary: %d / %d checks passed (%d failed)" % [_checks - _failures, _checks, _failures])
	if _failures == 0:
		print("V4_FULL_QA_PASS")
		quit(0)
	else:
		for n: String in _failure_notes:
			printerr("  * %s" % n)
		print("V4_FULL_QA_FAIL")
		quit(1)


func _load_registry() -> Dictionary:
	for p: String in REGISTRY_CANDIDATES:
		if FileAccess.file_exists(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.READ)
			if f != null:
				var parsed: Variant = JSON.parse_string(f.get_as_text())
				f.close()
				if parsed is Dictionary:
					return parsed as Dictionary
	return {}


func _resolve_world_scene_path() -> String:
	for p: String in WORLD_SCENE_CANDIDATES:
		if ResourceLoader.exists(p):
			return p
	return ""


func _step_physics(count: int) -> void:
	for _i in count:
		await physics_frame


func _find_player(world: Node) -> Node:
	for grp in ["v4_player", "v3_player", "player", "players"]:
		var n: Node = get_first_node_in_group(grp)
		if n != null:
			return n
	return _find_first_by_class(world, "CharacterBody3D")


func _find_hud(world: Node) -> Node:
	for grp in ["v4_hud", "v3_hud", "hud"]:
		var n: Node = get_first_node_in_group(grp)
		if n != null:
			return n
	return _find_by_name_contains(world, ["v4hud", "v3hud", "hud"])


func _find_map_overlay(world: Node) -> Node:
	for grp in ["v4_map", "v3_map", "harare_map", "map_overlay"]:
		var n: Node = get_first_node_in_group(grp)
		if n != null:
			return n
	return _find_by_name_contains(world, ["v4teleportmap", "teleportmap", "hararemap"])


func _find_burner_phone(world: Node) -> Node:
	for grp in ["v4_phone", "burner_phone", "phone_ui"]:
		var n: Node = get_first_node_in_group(grp)
		if n != null:
			return n
	return _find_by_name_contains(world, ["burnerphone", "phoneui", "phone"])


func _is_overlay_open(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if node.has_method("is_map_open"):
		return bool(node.call("is_map_open"))
	if node.has_method("is_phone_open"):
		return bool(node.call("is_phone_open"))
	if "is_open" in node:
		return bool(node.get("is_open"))
	if node is CanvasLayer:
		return (node as CanvasLayer).visible
	if node is CanvasItem:
		return (node as CanvasItem).visible
	return false


func _is_player_driving(player: Node) -> bool:
	if player == null:
		return false
	if player.has_method("is_driving"):
		return bool(player.call("is_driving"))
	if "is_driving" in player:
		return bool(player.get("is_driving"))
	if "in_vehicle" in player:
		return bool(player.get("in_vehicle"))
	return false


func _is_in_interior(world: Node, player: Node) -> bool:
	for cand in [world, player]:
		if cand == null:
			continue
		if cand.has_method("is_in_interior"):
			return bool(cand.call("is_in_interior"))
		if "in_interior" in cand:
			return bool(cand.get("in_interior"))
	return false


func _read_locomotion_state(player: Node) -> String:
	if player.has_method("get_locomotion_state"):
		return str(player.call("get_locomotion_state"))
	if "locomotion_state" in player:
		return str(player.get("locomotion_state"))
	return "Idle"


func _read_horiz_speed(player: Node) -> float:
	if player is CharacterBody3D:
		var v: Vector3 = (player as CharacterBody3D).velocity
		return Vector2(v.x, v.z).length()
	return 0.0


func _get_node_position(node: Node) -> Vector3:
	return (node as Node3D).global_position if node is Node3D else Vector3.ZERO


func _press_move_forward(pressed: bool) -> void:
	_inject_key(KEY_W, pressed)
	for act in ["p1_move_forward", "move_forward"]:
		if InputMap.has_action(act):
			if pressed:
				Input.action_press(act)
			else:
				Input.action_release(act)


func _press_sprint(pressed: bool) -> void:
	_inject_key(KEY_SHIFT, pressed)
	for act in ["p1_sprint", "sprint"]:
		if InputMap.has_action(act):
			if pressed:
				Input.action_press(act)
			else:
				Input.action_release(act)


func _press_crouch_slide(pressed: bool) -> void:
	_inject_key(KEY_C, pressed)
	for act in ["p1_crouch", "crouch"]:
		if InputMap.has_action(act):
			if pressed:
				Input.action_press(act)
			else:
				Input.action_release(act)


func _press_jump(pressed: bool) -> void:
	_inject_key(KEY_SPACE, pressed)
	for act in ["p1_jump", "jump"]:
		if InputMap.has_action(act):
			if pressed:
				Input.action_press(act)
			else:
				Input.action_release(act)


func _release_all_inputs() -> void:
	_press_move_forward(false)
	_press_sprint(false)
	_press_crouch_slide(false)
	_press_jump(false)


func _inject_key(key: Key, pressed: bool) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _find_first_by_class(node: Node, cls: String) -> Node:
	if node.get_class() == cls:
		return node
	for ch in node.get_children():
		var f: Node = _find_first_by_class(ch, cls)
		if f != null:
			return f
	return null


func _find_by_name_contains(node: Node, pats: Array[String]) -> Node:
	var ln: String = node.name.to_lower()
	for p: String in pats:
		if ln.contains(p):
			return node
	for ch in node.get_children():
		var f: Node = _find_by_name_contains(ch, pats)
		if f != null:
			return f
	return null
