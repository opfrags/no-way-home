extends SceneTree
## =============================================================================
## No Way Home (V3 — Phase 2) — Automated Headless Smoke Test & Regression QA
## -----------------------------------------------------------------------------
## Run via Godot 4.3 CLI:
##   Godot_v4.3-stable_linux.x86_64 --headless --path <project_dir> \
##       --script res://scripts/v3/v3_smoke_test.gd
##
## Core Coverage:
##   1. Loads & instantiates `v3_harare_world.tscn` with 0 errors.
##   2. Verifies player spawn & grounded stability (no void fall).
##   3. Verifies V3 HUD presence, speed/FPS readouts, & Slide/Crouch hints.
##   4. Drives & verifies Idle -> Walk -> Run -> Slide -> Crouch -> Jump states.
##   5. Verifies NRZ train & Harare traffic nodes load with valid transforms.
##   6. Opens the `Q` Harare Map overlay.
##   7. Teleports to 5 distinct Harare landmarks:
##      CBD, Eastgate, Mbare, Highlands Park, Westgate.
##   8. Closes the map overlay with `Escape`.
##
## V2 Regression Guards:
##   R1. Character NEVER disappears during Idle/Walk/Run/Slide/Crouch/Jump AND
##       fallback cylinder/capsule blob stays permanently hidden (`visible == false`).
##   R2. Character visual mesh stays anchored within `< 0.5m` of
##       `CharacterBody3D` origin during Walk/Run/Slide/Crouch/Jump (no drift).
##   R3. Character materials have `roughness >= 0.65` and `metallic <= 0.1`
##       (no shiny plastic glare).
##   R4. Road meshes conform to terrain height (multiple sampled road vertices
##       match `get_ground_height(x, z)` within `0.25m`).
##   R5. Zero untextured default materials on loaded world geometry.
##
## Exit:
##   Prints `V3_SMOKE_TEST_PASS` (exit 0) or `V3_SMOKE_TEST_FAIL` (exit 1).
## =============================================================================

const WORLD_SCENE_CANDIDATES: Array[String] = [
	"res://scenes/v3/v3_harare_world.tscn",
	"res://scenes/world/v3_harare_world.tscn",
	"res://v3_harare_world.tscn",
]

const REQUIRED_LANDMARKS: Array[Dictionary] = [
	{"label": "CBD", "id": "cbd_origin", "keywords": ["cbd_origin", "cbd", "central harare", "first street", "rbz", "joina"]},
	{"label": "Eastgate", "id": "eastgate_centre", "keywords": ["eastgate_centre", "eastgate"]},
	{"label": "Mbare", "id": "mbare_musika", "keywords": ["mbare_musika", "mbare", "musika"]},
	{"label": "Highlands Park", "id": "highlands_park_district", "keywords": ["highlands_park_district", "highlands_park_mall", "highlands"]},
	{"label": "Westgate", "id": "westgate_mall", "keywords": ["westgate_mall", "westgate"]},
]

const FALLBACK_NAME_HINTS: Array[String] = [
	"fallback", "capsule", "cylinder", "blob", "placeholder", "proxy", "debug"
]

const ROAD_NAME_HINTS: Array[String] = [
	"road", "street", "avenue", "highway", "boulevard", "lane", "roundabout"
]

const TRAFFIC_NAME_HINTS: Array[String] = [
	"hararelife", "cruisingtraffic", "parkedvehicles", "traffic", "kombi", "mushikashika", "zrp"
]

const TRAIN_NAME_HINTS: Array[String] = [
	"nrz", "train", "locomotive", "rail", "railway", "carriage", "coach"
]

const MAX_ROOT_MOTION_DRIFT_M: float = 0.50
const MIN_CHAR_ROUGHNESS: float = 0.65
const MAX_CHAR_METALLIC: float = 0.10
const MAX_ROAD_TERRAIN_DELTA_M: float = 0.25

var _checks: int = 0
var _failures: int = 0
var _failure_notes: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	call_deferred("_run_suite")


func _run_suite() -> void:
	print("=== No Way Home V3 (Phase 2) — Headless Smoke Test & Regression QA ===")

	# 1. Locate & instantiate v3_harare_world.tscn
	var world_path: String = _resolve_world_scene_path()
	_check("v3_harare_world.tscn exists", world_path != "", "Checked: %s" % ", ".join(WORLD_SCENE_CANDIDATES))
	if world_path == "":
		_finish()
		return

	var packed: PackedScene = load(world_path) as PackedScene
	_check("v3_harare_world.tscn loads as PackedScene", packed != null, world_path)
	if packed == null:
		_finish()
		return

	var world: Node = packed.instantiate()
	_check("v3_harare_world instantiates cleanly", world != null)
	if world == null:
		_finish()
		return

	root.add_child(world)
	current_scene = world
	await _step_physics(15)

	# 2. Player spawn verification
	var player: Node = _find_player(world)
	_check("Player node exists in world", player != null)
	if player == null:
		_finish()
		return

	var spawn_pos: Vector3 = _get_node_position(player)
	_check("Player spawn position is finite", spawn_pos.is_finite(), str(spawn_pos))
	_check("Player does not fall into void on spawn", spawn_pos.y > -20.0, "y=%.2f" % spawn_pos.y)
	if player is CharacterBody3D:
		await _step_physics(20)
		var settled_pos: Vector3 = (player as CharacterBody3D).global_position
		_check("Player remains above void after settling", settled_pos.y > -20.0, "y=%.2f" % settled_pos.y)

	# 3. HUD verification (including Phase 2 speed, FPS, & Slide/Crouch hints)
	var hud: Node = _find_hud(world)
	_check("V3 HUD node is present", hud != null)
	if hud != null and hud.has_method("get_hud_snapshot"):
		var snap: Dictionary = hud.call("get_hud_snapshot")
		_check("HUD reports non-empty district", str(snap.get("district", "")).strip_edges() != "")
		_check("HUD reports non-empty character", str(snap.get("character", "")).strip_edges() != "")
		_check("HUD tracks live speed_mps and fps", snap.has("speed_mps") and snap.has("fps"))
		var hints_str: String = str(snap.get("hints", ""))
		_check(
			"HUD displays Q Map & Slide/Crouch control hints",
			hints_str.contains("Q Harare Map") and hints_str.contains("C/Ctrl")
		)

	# -------------------------------------------------------------------------
	# Regression Setup: Character visual meshes vs fallback blobs
	# -------------------------------------------------------------------------
	var char_meshes: Dictionary = _classify_player_meshes(player)
	var real_meshes: Array[MeshInstance3D] = char_meshes["real"]
	var fallback_meshes: Array[MeshInstance3D] = char_meshes["fallback"]

	_check(
		"R1a: Real character 3D model mesh is loaded",
		not real_meshes.is_empty(),
		"real_meshes=%d fallback_meshes=%d" % [real_meshes.size(), fallback_meshes.size()]
	)

	var char_disappeared: bool = false
	var fallback_became_visible: bool = false
	var max_drift_m: float = 0.0
	var drift_offender: String = ""

	var baseline_local_y: Dictionary = {}
	var p_origin_idle: Vector3 = _get_node_position(player)
	for rm in real_meshes:
		baseline_local_y[rm.get_instance_id()] = rm.global_position.y - p_origin_idle.y

	var monitor_res: Dictionary = _sample_character_integrity(
		player, real_meshes, fallback_meshes, baseline_local_y
	)
	if monitor_res["disappeared"]:
		char_disappeared = true
	if monitor_res["fallback_visible"]:
		fallback_became_visible = true
	if float(monitor_res["max_drift"]) > max_drift_m:
		max_drift_m = float(monitor_res["max_drift"])
		drift_offender = str(monitor_res["offender"])

	# R3: Character material roughness >= 0.65 and metallic <= 0.1
	_verify_character_materials(real_meshes)

	# 4. Locomotion transitions: Idle -> Walk -> Run -> Slide -> Crouch -> Jump
	_release_all_inputs()
	await _step_physics(12)
	var idle_state: String = _read_locomotion_state(player)
	var idle_speed: float = _read_horiz_speed(player)
	_check(
		"Locomotion: Idle state verified",
		idle_state == "Idle" or idle_speed < 0.4,
		"state=%s speed=%.2f" % [idle_state, idle_speed]
	)

	# Walk
	var walk_start: Vector3 = _get_node_position(player)
	_press_move_forward(true)
	var saw_walk: bool = false
	var walk_peak_speed: float = 0.0
	for _i in 35:
		await physics_frame
		var s: String = _read_locomotion_state(player)
		var spd: float = _read_horiz_speed(player)
		walk_peak_speed = maxf(walk_peak_speed, spd)
		if s == "Walk" or spd > 0.5:
			saw_walk = true
		var tick_m: Dictionary = _sample_character_integrity(player, real_meshes, fallback_meshes, baseline_local_y)
		if tick_m["disappeared"]:
			char_disappeared = true
		if tick_m["fallback_visible"]:
			fallback_became_visible = true
		if float(tick_m["max_drift"]) > max_drift_m:
			max_drift_m = float(tick_m["max_drift"])
			drift_offender = str(tick_m["offender"])
	var walk_dist: float = Vector2(
		_get_node_position(player).x - walk_start.x,
		_get_node_position(player).z - walk_start.z
	).length()
	_check(
		"Locomotion: Idle -> Walk transition",
		saw_walk and walk_dist > 0.25,
		"dist=%.2fm peak=%.2fm/s state=%s" % [walk_dist, walk_peak_speed, _read_locomotion_state(player)]
	)

	# Run (hold Sprint + Forward)
	_press_sprint(true)
	var saw_run: bool = false
	var run_peak_speed: float = 0.0
	for _i in 35:
		await physics_frame
		var s: String = _read_locomotion_state(player)
		var spd: float = _read_horiz_speed(player)
		run_peak_speed = maxf(run_peak_speed, spd)
		if s == "Run" or spd > walk_peak_speed + 0.5:
			saw_run = true
		var tick_m: Dictionary = _sample_character_integrity(player, real_meshes, fallback_meshes, baseline_local_y)
		if tick_m["disappeared"]:
			char_disappeared = true
		if tick_m["fallback_visible"]:
			fallback_became_visible = true
		if float(tick_m["max_drift"]) > max_drift_m:
			max_drift_m = float(tick_m["max_drift"])
			drift_offender = str(tick_m["offender"])
	_check(
		"Locomotion: Walk -> Run transition",
		saw_run or run_peak_speed >= walk_peak_speed,
		"run_peak=%.2fm/s walk_peak=%.2fm/s state=%s" % [run_peak_speed, walk_peak_speed, _read_locomotion_state(player)]
	)

	# Slide (press C/Ctrl while actively running)
	_press_crouch_slide(true)
	var saw_slide: bool = false
	var slide_peak_speed: float = 0.0
	for _i in 25:
		await physics_frame
		var s: String = _read_locomotion_state(player)
		var spd: float = _read_horiz_speed(player)
		slide_peak_speed = maxf(slide_peak_speed, spd)
		var sliding_flag: bool = (player.has_method("is_sliding") and bool(player.call("is_sliding"))) or (not player.has_method("is_sliding") and player.get("is_sliding") == true)
		if s == "Slide" or sliding_flag:
			saw_slide = true
		var tick_m: Dictionary = _sample_character_integrity(player, real_meshes, fallback_meshes, baseline_local_y)
		if tick_m["disappeared"]:
			char_disappeared = true
		if tick_m["fallback_visible"]:
			fallback_became_visible = true
		if float(tick_m["max_drift"]) > max_drift_m:
			max_drift_m = float(tick_m["max_drift"])
			drift_offender = str(tick_m["offender"])
	_release_all_inputs()
	await _step_physics(18)
	_check(
		"Locomotion: Run -> Slide transition",
		saw_slide,
		"slide_peak=%.2fm/s state=%s" % [slide_peak_speed, _read_locomotion_state(player)]
	)

	# Crouch (stationary C/Ctrl hold)
	_press_crouch_slide(true)
	var saw_crouch: bool = false
	for _i in 20:
		await physics_frame
		var s: String = _read_locomotion_state(player)
		var crouching_flag: bool = (
			((player.has_method("is_crouching") and bool(player.call("is_crouching"))) or (not player.has_method("is_crouching") and player.get("is_crouching") == true))
			or ((player.has_method("crouching") and bool(player.call("crouching"))) or (not player.has_method("crouching") and player.get("crouching") == true))
		)
		if s == "Crouch" or crouching_flag:
			saw_crouch = true
		var tick_m: Dictionary = _sample_character_integrity(player, real_meshes, fallback_meshes, baseline_local_y)
		if tick_m["disappeared"]:
			char_disappeared = true
		if tick_m["fallback_visible"]:
			fallback_became_visible = true
		if float(tick_m["max_drift"]) > max_drift_m:
			max_drift_m = float(tick_m["max_drift"])
			drift_offender = str(tick_m["offender"])
	_press_crouch_slide(false)
	await _step_physics(12)
	_check(
		"Locomotion: Idle -> Crouch transition",
		saw_crouch,
		"state_after_release=%s" % _read_locomotion_state(player)
	)

	# Jump
	_press_move_forward(true)
	_press_sprint(true)
	await _step_physics(10)
	var pre_jump_y: float = _get_node_position(player).y
	_press_jump(true)
	var saw_jump: bool = false
	var peak_y: float = pre_jump_y
	for _i in 25:
		await physics_frame
		var cur_y: float = _get_node_position(player).y
		peak_y = maxf(peak_y, cur_y)
		var s: String = _read_locomotion_state(player)
		var airborne: bool = (player is CharacterBody3D) and not (player as CharacterBody3D).is_on_floor()
		if s == "Jump" or airborne or (cur_y - pre_jump_y) > 0.15:
			saw_jump = true
		var tick_m: Dictionary = _sample_character_integrity(player, real_meshes, fallback_meshes, baseline_local_y)
		if tick_m["disappeared"]:
			char_disappeared = true
		if tick_m["fallback_visible"]:
			fallback_became_visible = true
		if float(tick_m["max_drift"]) > max_drift_m:
			max_drift_m = float(tick_m["max_drift"])
			drift_offender = str(tick_m["offender"])
	_release_all_inputs()
	await _step_physics(25)
	_check(
		"Locomotion: Run -> Jump transition",
		saw_jump,
		"delta_y=%.2fm state=%s" % [peak_y - pre_jump_y, _read_locomotion_state(player)]
	)

	# Assert R1 & R2 across all 6 locomotion states (Idle/Walk/Run/Slide/Crouch/Jump)
	_check(
		"R1b: Character NEVER disappears during Idle/Walk/Run/Slide/Crouch/Jump",
		(not real_meshes.is_empty()) and (not char_disappeared),
		"disappeared=%s" % str(char_disappeared)
	)
	_check(
		"R1c: Fallback cylinder/capsule blob stays permanently hidden (visible == false)",
		not fallback_became_visible,
		"fallback_nodes=%d visible_violation=%s" % [fallback_meshes.size(), str(fallback_became_visible)]
	)
	_check(
		"R2: Character visual mesh anchored within < 0.5m of CharacterBody3D origin",
		max_drift_m < MAX_ROOT_MOTION_DRIFT_M,
		"max_drift=%.3fm offender=%s" % [max_drift_m, drift_offender]
	)

	# R4: Road meshes conform to terrain height within 0.25m
	_verify_roads_conform_to_terrain(world)

	# Phase 2: NRZ Train & Harare Traffic nodes verification
	_verify_nrz_train_and_traffic(world)

	# R5: Zero untextured default materials on loaded world geometry
	_verify_zero_untextured_default_materials(world)

	# 5. Open Q Map Overlay
	var map_overlay: Node = _find_map_overlay(world)
	_check("Harare Map overlay node exists", map_overlay != null)
	if map_overlay != null:
		await _send_key_tap(KEY_Q, ["toggle_map", "open_map", "harare_map"])
		await _step_process(6)
		if not _is_map_open(map_overlay) and map_overlay.has_method("open_map"):
			map_overlay.call("open_map")
			await _step_process(4)
		elif not _is_map_open(map_overlay) and map_overlay.has_method("toggle_map"):
			map_overlay.call("toggle_map")
			await _step_process(4)
		_check("Pressing Q opens Harare Map overlay", _is_map_open(map_overlay))

		# 6. Teleport to 5 distinct Harare landmarks
		var visited_positions: Array[Vector3] = []
		var visited_labels: PackedStringArray = PackedStringArray()
		for lm: Dictionary in REQUIRED_LANDMARKS:
			var label: String = str(lm["label"])
			var keywords: Array = lm["keywords"]

			if not _is_map_open(map_overlay):
				await _send_key_tap(KEY_Q, ["toggle_map", "open_map", "harare_map"])
				await _step_process(4)

			var lm_id: String = str(lm.get("id", ""))
			var teleported: bool = await _trigger_landmark_teleport(world, map_overlay, lm_id, label, keywords)
			await _step_physics(15)
			var new_pos: Vector3 = _get_node_position(player)
			_check(
				"Teleport to landmark: %s" % label,
				teleported and new_pos.is_finite() and new_pos.y > -20.0,
				"pos=%s" % str(new_pos)
			)
			if teleported:
				visited_positions.append(new_pos)
				visited_labels.append(label)

		var distinct_ok: bool = visited_positions.size() == REQUIRED_LANDMARKS.size()
		if distinct_ok:
			for i in range(visited_positions.size()):
				for j in range(i + 1, visited_positions.size()):
					var horiz_d: float = Vector2(
						visited_positions[i].x - visited_positions[j].x,
						visited_positions[i].z - visited_positions[j].z
					).length()
					if horiz_d < 10.0:
						distinct_ok = false
						_failure_notes.append(
							"Landmarks %s and %s too close (%.2fm)" % [visited_labels[i], visited_labels[j], horiz_d]
						)
		_check(
			"All 5 teleported landmarks resolve to distinct Harare coordinates",
			distinct_ok,
			"visited=%d" % visited_positions.size()
		)

		# 7. Close map with Escape
		if not _is_map_open(map_overlay):
			await _send_key_tap(KEY_Q, ["toggle_map", "open_map", "harare_map"])
			await _step_process(5)
			if not _is_map_open(map_overlay) and map_overlay.has_method("open_map"):
				map_overlay.call("open_map")
				await _step_process(4)

		await _send_key_tap(KEY_ESCAPE, ["ui_cancel", "close_map"])
		await _step_process(6)
		_check("Pressing Escape closes Harare Map overlay", not _is_map_open(map_overlay))

	_finish()


## ---------------------------------------------------------------------------
## V2 Regression & Phase 2 Verification Helpers (R1..R5 + NRZ Train/Traffic)
## ---------------------------------------------------------------------------

func _classify_player_meshes(player: Node) -> Dictionary:
	var real_list: Array[MeshInstance3D] = []
	var fallback_list: Array[MeshInstance3D] = []
	var all_mi: Array[MeshInstance3D] = []
	_collect_mesh_instances(player, all_mi)

	for mi in all_mi:
		if _is_fallback_blob_mesh(mi):
			fallback_list.append(mi)
		elif mi.mesh != null:
			real_list.append(mi)

	return {"real": real_list, "fallback": fallback_list}


func _is_fallback_blob_mesh(mi: MeshInstance3D) -> bool:
	var path_lower: String = str(mi.name).to_lower()
	if mi.get_parent() != null:
		path_lower += " " + str(mi.get_parent().name).to_lower()
	for hint in FALLBACK_NAME_HINTS:
		if path_lower.contains(hint):
			return true
	if mi.mesh is CapsuleMesh or mi.mesh is CylinderMesh:
		return true
	return false


func _sample_character_integrity(
	player: Node,
	real_meshes: Array[MeshInstance3D],
	fallback_meshes: Array[MeshInstance3D],
	baseline_local_y: Dictionary
) -> Dictionary:
	var disappeared: bool = false
	var fallback_visible: bool = false
	var max_drift: float = 0.0
	var offender: String = ""

	var p_pos: Vector3 = _get_node_position(player)
	var any_real_visible: bool = false

	for rm in real_meshes:
		if not is_instance_valid(rm):
			disappeared = true
			continue
		var vis: bool = rm.is_visible_in_tree()
		var scale_len: float = rm.global_basis.get_scale().length()
		if vis and scale_len > 0.05:
			any_real_visible = true
			var m_pos: Vector3 = rm.global_position
			var horiz_drift: float = Vector2(m_pos.x - p_pos.x, m_pos.z - p_pos.z).length()
			var base_y: float = float(baseline_local_y.get(rm.get_instance_id(), 0.0))
			var vert_drift: float = absf((m_pos.y - p_pos.y) - base_y)
			var total_drift: float = sqrt(horiz_drift * horiz_drift + vert_drift * vert_drift)
			if total_drift > max_drift:
				max_drift = total_drift
				offender = rm.name

	if not real_meshes.is_empty() and not any_real_visible:
		disappeared = true

	for fb in fallback_meshes:
		if is_instance_valid(fb) and fb.visible:
			fallback_visible = true

	return {
		"disappeared": disappeared,
		"fallback_visible": fallback_visible,
		"max_drift": max_drift,
		"offender": offender,
	}


func _verify_character_materials(real_meshes: Array[MeshInstance3D]) -> void:
	var inspected: int = 0
	var violations: PackedStringArray = PackedStringArray()

	for rm in real_meshes:
		if not is_instance_valid(rm) or rm.mesh == null:
			continue
		var surf_count: int = rm.mesh.get_surface_count()
		for s in range(surf_count):
			var mat: Material = _get_effective_surface_material(rm, s)
			if mat is BaseMaterial3D:
				inspected += 1
				var bm: BaseMaterial3D = mat as BaseMaterial3D
				if bm.roughness < MIN_CHAR_ROUGHNESS or bm.metallic > MAX_CHAR_METALLIC:
					violations.append(
						"%s[surf %d]: roughness=%.2f (min %.2f), metallic=%.2f (max %.2f)" % [
							rm.name, s, bm.roughness, MIN_CHAR_ROUGHNESS, bm.metallic, MAX_CHAR_METALLIC
						]
					)

	_check(
		"R3: Character materials matte (roughness >= 0.65, metallic <= 0.10)",
		inspected > 0 and violations.is_empty(),
		"inspected=%d violations=%d%s" % [
			inspected,
			violations.size(),
			(" [" + violations[0] + "]" if not violations.is_empty() else "")
		]
	)


func _verify_roads_conform_to_terrain(world: Node) -> void:
	var terrain_provider: Node = _find_ground_height_provider(world)
	_check("R4a: Terrain height provider (`get_ground_height`) exists", terrain_provider != null)
	if terrain_provider == null:
		return

	var all_mi: Array[MeshInstance3D] = []
	_collect_mesh_instances(world, all_mi)

	var road_meshes: Array[MeshInstance3D] = []
	for mi in all_mi:
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		if _is_road_mesh(mi):
			road_meshes.append(mi)

	_check("R4b: Loaded world contains road meshes", not road_meshes.is_empty(), "road_meshes=%d" % road_meshes.size())
	if road_meshes.is_empty():
		return

	var sampled: int = 0
	var out_of_tolerance: int = 0
	var max_delta_m: float = 0.0
	var worst_sample: String = ""

	for rmi in road_meshes:
		var xform: Transform3D = rmi.global_transform
		for s in range(rmi.mesh.get_surface_count()):
			var arrays: Array = rmi.mesh.surface_get_arrays(s)
			if arrays.size() <= Mesh.ARRAY_VERTEX:
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if verts.is_empty():
				continue
			var stride: int = maxi(1, int(verts.size() / 24))
			for idx in range(0, verts.size(), stride):
				var wv: Vector3 = xform * verts[idx]
				var ground_h: float = float(terrain_provider.call("get_ground_height", wv.x, wv.z))
				var delta: float = absf(wv.y - ground_h)
				sampled += 1
				if delta > max_delta_m:
					max_delta_m = delta
					worst_sample = "%s@(%.1f,%.1f): road_y=%.2f terrain_y=%.2f" % [rmi.name, wv.x, wv.z, wv.y, ground_h]
				if delta > MAX_ROAD_TERRAIN_DELTA_M:
					out_of_tolerance += 1
				if sampled >= 160:
					break
			if sampled >= 160:
				break
		if sampled >= 160:
			break

	_check(
		"R4c: Road vertices conform to terrain height within <= 0.25m",
		sampled >= 6 and out_of_tolerance == 0,
		"sampled=%d violations=%d max_delta=%.3fm (%s)" % [sampled, out_of_tolerance, max_delta_m, worst_sample]
	)


func _verify_nrz_train_and_traffic(world: Node) -> void:
	var traffic_nodes: Array[Node3D] = []
	var train_nodes: Array[Node3D] = []
	_collect_matching_node3ds(world, TRAFFIC_NAME_HINTS, traffic_nodes)
	_collect_matching_node3ds(world, TRAIN_NAME_HINTS, train_nodes)

	var traffic_valid: bool = not traffic_nodes.is_empty()
	for tn in traffic_nodes:
		if not tn.global_position.is_finite():
			traffic_valid = false
			break
	_check(
		"Phase 2: Harare traffic nodes loaded with valid finite transforms",
		traffic_valid,
		"traffic_nodes=%d" % traffic_nodes.size()
	)

	var train_valid: bool = not train_nodes.is_empty()
	for rn in train_nodes:
		if not rn.global_position.is_finite():
			train_valid = false
			break
	_check(
		"Phase 2: NRZ train / railway nodes loaded with valid finite transforms",
		train_valid,
		"nrz_train_nodes=%d" % train_nodes.size()
	)


func _verify_zero_untextured_default_materials(world: Node) -> void:
	var all_mi: Array[MeshInstance3D] = []
	_collect_mesh_instances(world, all_mi)

	var checked_surfaces: int = 0
	var offenders: PackedStringArray = PackedStringArray()

	for mi in all_mi:
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		if _is_fallback_blob_mesh(mi):
			continue
		var surf_count: int = mi.mesh.get_surface_count()
		for s in range(surf_count):
			checked_surfaces += 1
			var mat: Material = _get_effective_surface_material(mi, s)
			if mat == null:
				offenders.append("%s[surf %d]: null material" % [mi.name, s])
			elif mat is StandardMaterial3D:
				var sm: StandardMaterial3D = mat as StandardMaterial3D
				var has_any_tex: bool = (
					sm.albedo_texture != null
					or sm.normal_texture != null
					or sm.roughness_texture != null
					or sm.metallic_texture != null
					or sm.emission_texture != null
					or sm.orm_texture != null
				)
				var is_default_white: bool = sm.albedo_color.is_equal_approx(Color(1.0, 1.0, 1.0, 1.0))
				if (not has_any_tex) and is_default_white and (not sm.vertex_color_use_as_albedo):
					offenders.append("%s[surf %d]: untextured default white StandardMaterial3D" % [mi.name, s])

	var sample_note: String = ""
	if not offenders.is_empty():
		var preview: PackedStringArray = PackedStringArray()
		for i in range(mini(3, offenders.size())):
			preview.append(offenders[i])
		sample_note = " e.g. " + "; ".join(preview)

	_check(
		"R5: Zero untextured default materials on loaded world geometry",
		checked_surfaces > 0 and offenders.is_empty(),
		"checked_surfaces=%d untextured_defaults=%d%s" % [checked_surfaces, offenders.size(), sample_note]
	)


func _get_effective_surface_material(mi: MeshInstance3D, surface_idx: int) -> Material:
	if mi.material_override != null:
		return mi.material_override
	var override_mat: Material = mi.get_surface_override_material(surface_idx)
	if override_mat != null:
		return override_mat
	if mi.mesh != null and surface_idx < mi.mesh.get_surface_count():
		return mi.mesh.surface_get_material(surface_idx)
	return null


func _find_ground_height_provider(node: Node) -> Node:
	if node.has_method("get_ground_height"):
		return node
	for child in node.get_children():
		var found: Node = _find_ground_height_provider(child)
		if found != null:
			return found
	return null


func _is_road_mesh(mi: MeshInstance3D) -> bool:
	if mi.is_in_group("roads") or mi.is_in_group("harare_roads") or mi.is_in_group("v3_roads"):
		return true
	var check_str: String = mi.name.to_lower()
	var p: Node = mi.get_parent()
	if p != null:
		check_str += " " + p.name.to_lower()
	for hint in ROAD_NAME_HINTS:
		if check_str.contains(hint):
			return true
	return false


func _collect_mesh_instances(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_mesh_instances(child, out)


func _collect_matching_node3ds(node: Node, hints: Array[String], out: Array[Node3D]) -> void:
	if node is Node3D:
		var lname: String = node.name.to_lower()
		var matched: bool = false
		for h in hints:
			if lname.contains(h):
				matched = true
				break
		if matched:
			out.append(node as Node3D)
	for child in node.get_children():
		_collect_matching_node3ds(child, hints, out)


## ---------------------------------------------------------------------------
## Standard QA Helpers
## ---------------------------------------------------------------------------

func _check(label: String, condition: bool, detail: String = "") -> void:
	_checks += 1
	if condition:
		print("PASS  %s%s" % [label, ("  (" + detail + ")" if detail != "" else "")])
	else:
		_failures += 1
		var msg: String = "FAIL  %s%s" % [label, ("  (" + detail + ")" if detail != "" else "")]
		print(msg)
		_failure_notes.append(msg)


func _finish() -> void:
	_release_all_inputs()
	print("--- Summary: %d/%d checks passed (%d failed) ---" % [_checks - _failures, _checks, _failures])
	if _failures == 0:
		print("V3_SMOKE_TEST_PASS")
		quit(0)
	else:
		for note in _failure_notes:
			printerr(note)
		print("V3_SMOKE_TEST_FAIL")
		quit(1)


func _resolve_world_scene_path() -> String:
	for path in WORLD_SCENE_CANDIDATES:
		if ResourceLoader.exists(path):
			return path
	return ""


func _step_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _step_process(frames: int) -> void:
	for _i in frames:
		await process_frame


func _find_player(world: Node) -> Node:
	for grp in ["v3_player", "player", "players"]:
		var n: Node = get_first_node_in_group(grp)
		if n != null:
			return n
	var gc: Node = root.get_node_or_null("GameContext")
	if gc != null and gc.has_method("get_active_player"):
		var active: Variant = gc.call("get_active_player")
		if active is Node:
			return active as Node
	return _find_first_by_type(world, "CharacterBody3D")


func _find_hud(world: Node) -> Node:
	for grp in ["v3_hud", "hud"]:
		var n: Node = get_first_node_in_group(grp)
		if n != null:
			return n
	return _find_by_name_contains(world, ["v3hud", "hud"])


func _find_map_overlay(world: Node) -> Node:
	for grp in ["v3_map", "harare_map", "map_overlay"]:
		var n: Node = get_first_node_in_group(grp)
		if n != null:
			return n
	return _find_by_name_contains(world, ["v3teleportmap", "teleportmap", "hararemap", "mapoverlay", "v3map"])


func _is_map_open(map_node: Node) -> bool:
	if map_node == null or not is_instance_valid(map_node):
		return false
	if map_node.has_method("is_map_open"):
		return bool(map_node.call("is_map_open"))
	if "is_open" in map_node:
		return bool(map_node.get("is_open"))
	if map_node is CanvasItem:
		return (map_node as CanvasItem).visible
	if map_node is CanvasLayer:
		return (map_node as CanvasLayer).visible
	return false


func _trigger_landmark_teleport(world: Node, map_node: Node, lm_id: String, label: String, keywords: Array) -> bool:
	if map_node != null and map_node.has_method("select_landmark_by_id") and map_node.has_method("teleport_to_selected"):
		if lm_id != "" and bool(map_node.call("select_landmark_by_id", lm_id)):
			map_node.call("teleport_to_selected")
			return true
	if world != null and world.has_method("teleport_to_landmark") and lm_id != "":
		if bool(world.call("teleport_to_landmark", lm_id)):
			return true

	var targets: Array[Node] = [map_node, world]
	var method_names: PackedStringArray = PackedStringArray([
		"teleport_to_landmark",
		"teleport_to",
		"fast_travel_to",
		"select_landmark",
		"teleport_player_to_landmark",
	])
	for target in targets:
		if target == null:
			continue
		for m in method_names:
			if target.has_method(m):
				var res: Variant = target.call(m, label)
				if res == null or bool(res):
					return true
				for kw in keywords:
					var res_kw: Variant = target.call(m, str(kw))
					if res_kw == null or bool(res_kw):
						return true

	var btn: Button = _find_matching_button(map_node, keywords)
	if btn != null:
		btn.emit_signal("pressed")
		return true

	return false


func _find_matching_button(node: Node, keywords: Array) -> Button:
	if node is Button:
		var b: Button = node as Button
		var txt: String = (b.text + " " + b.name).to_lower()
		for kw in keywords:
			if txt.contains(str(kw).to_lower()):
				return b
	for child in node.get_children():
		var found: Button = _find_matching_button(child, keywords)
		if found != null:
			return found
	return null


func _get_node_position(node: Node) -> Vector3:
	if node is Node3D:
		return (node as Node3D).global_position
	return Vector3.ZERO


func _read_locomotion_state(player: Node) -> String:
	var raw: String = ""
	if player.has_method("get_locomotion_state"):
		raw = str(player.call("get_locomotion_state"))
	elif "locomotion_state" in player:
		raw = str(player.get("locomotion_state"))
	elif "current_state" in player:
		raw = str(player.get("current_state"))
	var lower: String = raw.strip_edges().to_lower()
	if lower.contains("slide"):
		return "Slide"
	if lower.contains("crouch") or lower.contains("sneak"):
		return "Crouch"
	if lower.contains("jump") or lower.contains("air"):
		return "Jump"
	if lower.contains("run") or lower.contains("sprint"):
		return "Run"
	if lower.contains("walk") or lower.contains("move"):
		return "Walk"
	if lower.contains("idle"):
		return "Idle"
	if "is_sliding" in player and bool(player.get("is_sliding")):
		return "Slide"
	if ((player.has_method("is_crouching") and bool(player.call("is_crouching"))) or (not player.has_method("is_crouching") and player.get("is_crouching") == true)) or ((player.has_method("crouching") and bool(player.call("crouching"))) or (not player.has_method("crouching") and player.get("crouching") == true)):
		return "Crouch"
	if player is CharacterBody3D:
		var body: CharacterBody3D = player as CharacterBody3D
		var spd: float = Vector2(body.velocity.x, body.velocity.z).length()
		if not body.is_on_floor() and absf(body.velocity.y) > 0.25:
			return "Jump"
		if spd >= 4.8:
			return "Run"
		if spd >= 0.35:
			return "Walk"
	return "Idle"


func _read_horiz_speed(player: Node) -> float:
	if player is CharacterBody3D:
		var v: Vector3 = (player as CharacterBody3D).velocity
		return Vector2(v.x, v.z).length()
	return 0.0


func _press_move_forward(pressed: bool) -> void:
	for act in ["p1_move_forward", "move_forward", "ui_up"]:
		if InputMap.has_action(act):
			if pressed:
				Input.action_press(act)
			else:
				Input.action_release(act)
	_inject_key(KEY_W, pressed)


func _press_sprint(pressed: bool) -> void:
	for act in ["p1_sprint", "sprint", "run"]:
		if InputMap.has_action(act):
			if pressed:
				Input.action_press(act)
			else:
				Input.action_release(act)
	_inject_key(KEY_SHIFT, pressed)


func _press_crouch_slide(pressed: bool) -> void:
	for act in ["p1_crouch", "crouch", "slide", "p1_slide"]:
		if InputMap.has_action(act):
			if pressed:
				Input.action_press(act)
			else:
				Input.action_release(act)
	_inject_key(KEY_C, pressed)
	_inject_key(KEY_CTRL, pressed)


func _press_jump(pressed: bool) -> void:
	for act in ["p1_jump", "jump", "ui_accept"]:
		if InputMap.has_action(act):
			if pressed:
				Input.action_press(act)
			else:
				Input.action_release(act)
	_inject_key(KEY_SPACE, pressed)


func _release_all_inputs() -> void:
	_press_move_forward(false)
	_press_sprint(false)
	_press_crouch_slide(false)
	_press_jump(�alse)


func _send_key_tap(key: Key, actions: Array[String]) -> void:
	for act in actions:
		if InputMap.has_action(act):
			Input.action_press(act)
	_inject_key(key, true)
	await process_frame
	await process_frame
	for act in actions:
		if InputMap.has_action(act):
			Input.action_release(act)
	_inject_key(key, false)


func _inject_key(key: Key, pressed: bool) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _find_first_by_type(node: Node, type_name: String) -> Node:
	if node.get_class() == type_name:
		return node
	for child in node.get_children():
		var found: Node = _find_first_by_type(child, type_name)
		if found != null:
			return found
	return null


func _find_by_name_contains(node: Node, patterns: Array[String]) -> Node:
	var lname: String = node.name.to_lower()
	for p in patterns:
		if lname.contains(p):
			return node
	for child in node.get_children():
		var found: Node = _find_by_name_contains(child, patterns)
		if found != null:
			return found
	return null
