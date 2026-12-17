class_name V5HarareMissions
extends Node3D
## =============================================================================
## No Way Home (V5) — Harare CBD Open-World Story Missions & Side-Quests System
## -----------------------------------------------------------------------------
## Drives 8 playable Harare CBD missions (3 Main Story + 5 Street Hustles) tied
## to V10 Hero Characters (Aria Blake, Tendai "Viper" Moyo / Jacket Man, and the
## 512 Harare citizens) and V10 World Zones (Joina City Plaza, Harare Roast
## Coffee Bar, TM Pick n Pay Loading Bay, Construction Zone, CBD Bike Racks).
##
## Features:
##   1. Loads missions from res://data/missions/harare_missions.json
##   2. Sleek 3D GTA-style golden beacon ring, vertical light pillar & floating
##      chevron at the active mission waypoint (ground-snapped & animated)
##   3. Crisp top-left Active Mission HUD tracker:
##      - MISSION: <Title>
##      - Active objective text (with live progress count for citizen missions)
##      - Live distance in meters (e.g. "42m")
##      - $USD wallet counter
##   4. [J] key opens the Mission Journal overlay (switch active mission anytime,
##      view Main Story & Side Hustles; [Shift+J] quick-cycles active mission)
##   5. Auto-completes proximity & citizen-talk/discovery objectives and displays
##      a stylish "MISSION COMPLETE  +$150" celebration banner
## =============================================================================

signal mission_started(mission_id: String, mission_data: Dictionary)
signal objective_updated(mission_id: String, objective_index: int, objective_data: Dictionary)
signal mission_completed(mission_id: String, reward_usd: int, total_wallet_usd: int)
signal wallet_changed(new_balance_usd: int, delta_usd: int)
signal journal_toggled(is_open: bool)

const MISSIONS_JSON_PATH: String = "res://data/missions/harare_missions.json"
const DEFAULT_PROXIMITY_RADIUS: float = 4.5
const BANNER_HOLD_SECONDS: float = 3.8
const BANNER_FADE_SECONDS: float = 0.45
const HUD_LAYER_INDEX: int = 28

# -----------------------------------------------------------------------------
# Visual Palette (Matches No Way Home V5 Dark-Navy & Harare Amber/Gold Theme)
# -----------------------------------------------------------------------------
const COLOR_SCRIM := Color(0.02, 0.04, 0.08, 0.76)
const COLOR_GLASS_DARK := Color(0.04, 0.07, 0.13, 0.91)
const COLOR_GLASS_DEEP := Color(0.03, 0.05, 0.10, 0.96)
const COLOR_GLASS_CARD := Color(0.06, 0.10, 0.18, 0.94)
const COLOR_AMBER_GOLD := Color(0.95, 0.76, 0.28, 1.0)
const COLOR_AMBER_BRIGHT := Color(1.0, 0.88, 0.48, 1.0)
const COLOR_AMBER_BORDER := Color(0.95, 0.76, 0.28, 0.68)
const COLOR_AMBER_SOFT := Color(0.95, 0.76, 0.28, 0.18)
const COLOR_TEAL_ACCENT := Color(0.26, 0.84, 0.78, 1.0)
const COLOR_TEAL_SOFT := Color(0.26, 0.84, 0.78, 0.18)
const COLOR_GREEN_CASH := Color(0.32, 0.88, 0.52, 1.0)
const COLOR_GREEN_SOFT := Color(0.22, 0.76, 0.42, 0.20)
const COLOR_TEXT_MAIN := Color(0.96, 0.96, 0.98, 1.0)
const COLOR_TEXT_WARM := Color(0.94, 0.90, 0.82, 0.95)
const COLOR_TEXT_MUTED := Color(0.66, 0.72, 0.82, 1.0)

@export var auto_initialize_on_ready: bool = true
@export var starting_wallet_usd: int = 0
@export var enable_3d_beacon: bool = true

# -----------------------------------------------------------------------------
# External References
# -----------------------------------------------------------------------------
var _player: Node3D = null
var _crowd_manager: Node = null
var _ground_height_fn: Callable = Callable()

# -----------------------------------------------------------------------------
# Mission Runtime State
# -----------------------------------------------------------------------------
var _missions: Array[Dictionary] = []
var _missions_by_id: Dictionary = {}
var _completed_ids: Dictionary = {}
var _objective_index_by_mission: Dictionary = {}
var _active_mission_id: String = ""
var _wallet_usd: int = 0

var _talked_citizen_ids: Dictionary = {}
var _known_discovered_count: int = 0
var _initialized: bool = false
var _is_journal_open: bool = false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _auto_discover_timer: float = 0.0
var _sim_time: float = 0.0

# -----------------------------------------------------------------------------
# 3D Golden Beacon Nodes
# -----------------------------------------------------------------------------
var _beacon_root: Node3D = null
var _beacon_outer_ring: MeshInstance3D = null
var _beacon_inner_ring: MeshInstance3D = null
var _beacon_pillar: MeshInstance3D = null
var _beacon_chevron: MeshInstance3D = null
var _beacon_light: OmniLight3D = null
var _beacon_ring_mat: StandardMaterial3D = null
var _beacon_pillar_mat: StandardMaterial3D = null

# -----------------------------------------------------------------------------
# HUD & Journal UI Nodes
# -----------------------------------------------------------------------------
var _hud_layer: CanvasLayer = null
var _hud_root: Control = null

# Top-Left Active Mission Tracker
var _tracker_panel: PanelContainer = null
var _tracker_badge_panel: PanelContainer = null
var _tracker_badge_label: Label = null
var _tracker_wallet_label: Label = null
var _tracker_title_label: Label = null
var _tracker_objective_label: Label = null
var _tracker_distance_label: Label = null
var _tracker_hint_label: Label = null

# Top-Center Mission Complete Banner
var _banner_panel: PanelContainer = null
var _banner_header_label: Label = null
var _banner_title_label: Label = null
var _banner_message_label: Label = null
var _banner_timer: float = 0.0
var _banner_active: bool = false

# Mission Journal Overlay ([J])
var _journal_scrim: ColorRect = null
var _journal_panel: PanelContainer = null
var _journal_wallet_label: Label = null
var _journal_progress_label: Label = null
var _journal_list_vbox: VBoxContainer = null


# =============================================================================
# LIFECYCLE
# =============================================================================

func _ready() -> void:
	if auto_initialize_on_ready and not _initialized:
		setup(_player, _crowd_manager, _ground_height_fn)


func setup(
	player: Node3D = null,
	crowd_manager: Node = null,
	ground_height_fn: Callable = Callable()
) -> Dictionary:
	_initialized = true
	_wallet_usd = maxi(_wallet_usd, starting_wallet_usd)
	if ground_height_fn.is_valid():
		_ground_height_fn = ground_height_fn

	if player != null and is_instance_valid(player):
		_player = player
	if crowd_manager != null and is_instance_valid(crowd_manager):
		set_crowd_manager(crowd_manager)

	_load_missions_json()
	_build_3d_beacon()
	_build_hud_and_journal()

	if _player == null or _crowd_manager == null:
		_try_auto_bind_scene_nodes()

	# Activate the first incomplete Main Story mission by default
	if _active_mission_id.is_empty() or not _missions_by_id.has(_active_mission_id):
		var first_id: String = _find_next_incomplete_mission_id()
		if not first_id.is_empty():
			set_active_mission(first_id)
		else:
			_refresh_tracker_ui()
			_update_beacon_placement()

	return get_mission_stats()


func _process(delta: float) -> void:
	if not _initialized:
		return
	var dt: float = clampf(delta, 0.0, 0.1)
	_sim_time += dt

	# Periodically resolve player & crowd manager if scene nodes were added later
	if _player == null or not is_instance_valid(_player) or _crowd_manager == null or not is_instance_valid(_crowd_manager):
		_auto_discover_timer += dt
		if _auto_discover_timer >= 0.75:
			_auto_discover_timer = 0.0
			_try_auto_bind_scene_nodes()

	# Sync discovered count from crowd manager if available
	_sync_crowd_discovery_count()

	# Animate 3D beacon & evaluate active objective
	_animate_beacon(dt)
	_evaluate_active_objective()

	# Update HUD distance and completion banner animation
	_update_live_distance_ui()
	_tick_completion_banner(dt)


func _unhandled_input(event: InputEvent) -> void:
	if not _initialized:
		return
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return

	# Do not hijack keys while the user is typing in a text field
	var vp: Viewport = get_viewport()
	if vp != null:
		var focus_owner: Control = vp.gui_get_focus_owner()
		if focus_owner is LineEdit or focus_owner is TextEdit:
			return

	if kev.keycode == KEY_ESCAPE and _is_journal_open:
		close_journal()
		if vp != null:
			vp.set_input_as_handled()
		return

	if kev.keycode == KEY_J:
		if kev.shift_pressed:
			cycle_active_mission()
		else:
			toggle_journal()
		if vp != null:
			vp.set_input_as_handled()


# =============================================================================
# PUBLIC API
# =============================================================================

func set_player(player: Node3D) -> void:
	_player = player
	_update_live_distance_ui()


func set_crowd_manager(crowd_manager: Node) -> void:
	if _crowd_manager == crowd_manager:
		return
	if _crowd_manager != null and is_instance_valid(_crowd_manager):
		if _crowd_manager.has_signal("npc_discovered"):
			var prev_cb := Callable(self, "_on_crowd_npc_discovered")
			if _crowd_manager.is_connected("npc_discovered", prev_cb):
				_crowd_manager.disconnect("npc_discovered", prev_cb)

	_crowd_manager = crowd_manager
	if _crowd_manager != null and is_instance_valid(_crowd_manager):
		if _crowd_manager.has_signal("npc_discovered"):
			var cb := Callable(self, "_on_crowd_npc_discovered")
			if not _crowd_manager.is_connected("npc_discovered", cb):
				_crowd_manager.connect("npc_discovered", cb)
		_sync_crowd_discovery_count()


func set_active_mission(mission_id: String) -> bool:
	if not _missions_by_id.has(mission_id):
		return false
	if _completed_ids.has(mission_id):
		return false

	_active_mission_id = mission_id
	if not _objective_index_by_mission.has(mission_id):
		_objective_index_by_mission[mission_id] = 0

	_update_beacon_placement()
	_refresh_tracker_ui()
	if _is_journal_open:
		_rebuild_journal_list()

	var m_data: Dictionary = (_missions_by_id[mission_id] as Dictionary).duplicate(true)
	mission_started.emit(mission_id, m_data)
	return true


func cycle_active_mission() -> String:
	var incomplete_ids: Array[String] = []
	for m: Dictionary in _missions:
		var mid: String = str(m.get("id", ""))
		if not mid.is_empty() and not _completed_ids.has(mid):
			incomplete_ids.append(mid)

	if incomplete_ids.is_empty():
		return ""

	var cur_idx: int = incomplete_ids.find(_active_mission_id)
	var next_idx: int = (cur_idx + 1) % incomplete_ids.size()
	var next_id: String = incomplete_ids[next_idx]
	set_active_mission(next_id)
	return next_id


func toggle_journal() -> bool:
	if _is_journal_open:
		close_journal()
	else:
		open_journal()
	return _is_journal_open


func open_journal() -> void:
	if _is_journal_open or _journal_scrim == null:
		return
	_is_journal_open = true
	_previous_mouse_mode = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_rebuild_journal_list()
	_journal_scrim.visible = true
	journal_toggled.emit(true)


func close_journal() -> void:
	if not _is_journal_open or _journal_scrim == null:
		return
	_is_journal_open = false
	_journal_scrim.visible = false
	Input.set_mouse_mode(_previous_mouse_mode)
	journal_toggled.emit(false)


func notify_citizen_talked(npc_id: String) -> void:
	if npc_id.is_empty():
		return
	if not _talked_citizen_ids.has(npc_id):
		_talked_citizen_ids[npc_id] = true
	_known_discovered_count = maxi(_known_discovered_count, _talked_citizen_ids.size())
	_check_citizen_objective_completion(npc_id)
	_refresh_tracker_ui()
	if _is_journal_open:
		_rebuild_journal_list()


func get_active_mission() -> Dictionary:
	if _active_mission_id.is_empty() or not _missions_by_id.has(_active_mission_id):
		return {}
	var rec: Dictionary = (_missions_by_id[_active_mission_id] as Dictionary).duplicate(true)
	rec["active_objective_index"] = int(_objective_index_by_mission.get(_active_mission_id, 0))
	return rec


func get_all_missions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Dictionary in _missions:
		var copy: Dictionary = m.duplicate(true)
		var mid: String = str(copy.get("id", ""))
		copy["completed"] = _completed_ids.has(mid)
		copy["active"] = (mid == _active_mission_id)
		copy["active_objective_index"] = int(_objective_index_by_mission.get(mid, 0))
		out.append(copy)
	return out


func get_wallet_usd() -> int:
	return _wallet_usd


func is_mission_completed(mission_id: String) -> bool:
	return _completed_ids.has(mission_id)


func get_mission_stats() -> Dictionary:
	var main_total: int = 0
	var main_done: int = 0
	var side_total: int = 0
	var side_done: int = 0
	for m: Dictionary in _missions:
		var mid: String = str(m.get("id", ""))
		var mtype: String = str(m.get("type", "side"))
		if mtype == "main":
			main_total += 1
			if _completed_ids.has(mid):
				main_done += 1
		else:
			side_total += 1
			if _completed_ids.has(mid):
				side_done += 1
	return {
		"total_missions": _missions.size(),
		"completed_missions": _completed_ids.size(),
		"main_total": main_total,
		"main_completed": main_done,
		"side_total": side_total,
		"side_completed": side_done,
		"active_mission_id": _active_mission_id,
		"wallet_usd": _wallet_usd,
		"citizens_talked": _get_effective_citizen_count(),
	}


# =============================================================================
# MISSION DATA LOADING
# =============================================================================

func _load_missions_json() -> void:
	_missions.clear()
	_missions_by_id.clear()

	var json_text: String = ""
	if FileAccess.file_exists(MISSIONS_JSON_PATH):
		json_text = FileAccess.get_file_as_string(MISSIONS_JSON_PATH)
	else:
		var abs_path: String = ProjectSettings.globalize_path(MISSIONS_JSON_PATH)
		if FileAccess.file_exists(abs_path):
			json_text = FileAccess.get_file_as_string(abs_path)

	var raw_missions: Array = []
	if not json_text.is_empty():
		var parsed: Variant = JSON.parse_string(json_text)
		if parsed is Dictionary:
			var d: Dictionary = parsed as Dictionary
			if d.has("missions") and d["missions"] is Array:
				raw_missions = d["missions"] as Array
		elif parsed is Array:
			raw_missions = parsed as Array

	if raw_missions.is_empty():
		push_warning("[V5HarareMissions] Could not load %s; using built-in fallback mission." % MISSIONS_JSON_PATH)
		raw_missions = [
			{
				"id": "first_contact_joina",
				"title": "First Contact at Joina Plaza",
				"type": "main",
				"giver": "Aria Blake",
				"description": "Meet Aria Blake at Joina City Main Plaza.",
				"objectives": [
					{
						"id": "meet_aria_joina",
						"text": "Meet Aria Blake at Joina City Main Plaza",
						"type": "talk_or_reach",
						"target_npc_id": "hero_aria_blake",
						"position": [-515.8, 0.0, 263.5],
						"radius": 4.2,
					}
				],
				"reward_usd": 150,
				"completion_message": "Aria passed you the Beitbridge container lead.",
			}
		]

	for entry_v: Variant in raw_missions:
		if not (entry_v is Dictionary):
			continue
		var norm: Dictionary = _normalize_mission(entry_v as Dictionary)
		var mid: String = str(norm["id"])
		if mid.is_empty():
			continue
		_missions.append(norm)
		_missions_by_id[mid] = norm
		if not _objective_index_by_mission.has(mid):
			_objective_index_by_mission[mid] = 0


func _normalize_mission(src: Dictionary) -> Dictionary:
	var rec: Dictionary = src.duplicate(true)
	var mid: String = str(rec.get("id", "")).strip_edges()
	var title: String = str(rec.get("title", "Harare Mission")).strip_edges()
	var mtype: String = str(rec.get("type", "side")).to_lower().strip_edges()
	if mtype != "main" and mtype != "side":
		mtype = "side"

	var norm_objectives: Array[Dictionary] = []
	var raw_objs: Variant = rec.get("objectives", [])
	if raw_objs is Array:
		for obj_v: Variant in (raw_objs as Array):
			if not (obj_v is Dictionary):
				continue
			var o: Dictionary = (obj_v as Dictionary).duplicate(true)
			var pos_vec: Vector3 = _parse_vec3(o.get("position", [-519.2, 0.0, 268.0]))
			o["position_vec3"] = pos_vec
			o["type"] = str(o.get("type", "reach")).to_lower().strip_edges()
			o["text"] = str(o.get("text", title)).strip_edges()
			o["radius"] = float(o.get("radius", DEFAULT_PROXIMITY_RADIUS))
			o["target_count"] = int(o.get("target_count", 1))
			o["target_npc_id"] = str(o.get("target_npc_id", "")).strip_edges()
			norm_objectives.append(o)

	rec["id"] = mid
	rec["title"] = title
	rec["type"] = mtype
	rec["giver"] = str(rec.get("giver", "Harare Contact"))
	rec["description"] = str(rec.get("description", ""))
	rec["objectives"] = norm_objectives
	rec["reward_usd"] = int(rec.get("reward_usd", 100))
	rec["completion_message"] = str(rec.get("completion_message", "Mission accomplished."))
	return rec


func _parse_vec3(raw: Variant) -> Vector3:
	if raw is Vector3:
		return raw as Vector3
	if raw is Array and (raw as Array).size() >= 3:
		var a: Array = raw as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3(-519.2, 0.0, 268.0)


# =============================================================================
# OBJECTIVE TRACKING & AUTO-COMPLETION
# =============================================================================

func _get_active_objective() -> Dictionary:
	if _active_mission_id.is_empty() or not _missions_by_id.has(_active_mission_id):
		return {}
	if _completed_ids.has(_active_mission_id):
		return {}
	var m: Dictionary = _missions_by_id[_active_mission_id] as Dictionary
	var objs: Array = m.get("objectives", []) as Array
	var idx: int = int(_objective_index_by_mission.get(_active_mission_id, 0))
	if idx < 0 or idx >= objs.size():
		return {}
	return objs[idx] as Dictionary


func _get_active_waypoint_world_pos() -> Vector3:
	var obj: Dictionary = _get_active_objective()
	if obj.is_empty():
		return Vector3.ZERO

	# If targeting a Hero NPC, track their live node position when available
	var target_npc: String = str(obj.get("target_npc_id", ""))
	if not target_npc.is_empty() and _crowd_manager != null and is_instance_valid(_crowd_manager):
		if _crowd_manager.has_method("get_hero_npc_node"):
			var hero_v: Variant = _crowd_manager.call("get_hero_npc_node", target_npc)
			if hero_v is Node3D and is_instance_valid(hero_v):
				var hero_node: Node3D = hero_v as Node3D
				return hero_node.global_position if hero_node.is_inside_tree() else hero_node.position

	var base_pos: Vector3 = obj.get("position_vec3", Vector3.ZERO) as Vector3
	var gy: float = _sample_ground_y(base_pos.x, base_pos.z)
	return Vector3(base_pos.x, gy, base_pos.z)


func _evaluate_active_objective() -> void:
	if _active_mission_id.is_empty() or _completed_ids.has(_active_mission_id):
		return
	var obj: Dictionary = _get_active_objective()
	if obj.is_empty():
		return

	var obj_type: String = str(obj.get("type", "reach"))
	if obj_type == "talk_citizens" or obj_type == "discover_citizens":
		var target_cnt: int = maxi(int(obj.get("target_count", 5)), 1)
		if _get_effective_citizen_count() >= target_cnt:
			_complete_current_objective()
		return

	# Proximity check for "reach" and "talk_or_reach"
	var player_pos: Vector3 = _get_player_position()
	if player_pos == Vector3.INF:
		return

	var target_pos: Vector3 = _get_active_waypoint_world_pos()
	var radius: float = float(obj.get("radius", DEFAULT_PROXIMITY_RADIUS))
	if radius <= 0.1:
		radius = DEFAULT_PROXIMITY_RADIUS

	var dx: float = player_pos.x - target_pos.x
	var dz: float = player_pos.z - target_pos.z
	var dist_xz: float = sqrt(dx * dx + dz * dz)
	if dist_xz <= radius:
		_complete_current_objective()


func _on_crowd_npc_discovered(npc_id: String, discovered_count: int, _total_count: int) -> void:
	if not npc_id.is_empty():
		_talked_citizen_ids[npc_id] = true
	_known_discovered_count = maxi(_known_discovered_count, discovered_count)
	_check_citizen_objective_completion(npc_id)
	_refresh_tracker_ui()
	if _is_journal_open:
		_rebuild_journal_list()


func _sync_crowd_discovery_count() -> void:
	if _crowd_manager == null or not is_instance_valid(_crowd_manager):
		return
	if _crowd_manager.has_method("get_discovered_count"):
		var cnt: int = int(_crowd_manager.call("get_discovered_count"))
		if cnt > _known_discovered_count:
			_known_discovered_count = cnt
			_check_citizen_objective_completion("")
			_refresh_tracker_ui()


func _get_effective_citizen_count() -> int:
	return maxi(_known_discovered_count, _talked_citizen_ids.size())


func _check_citizen_objective_completion(npc_id: String) -> void:
	if _active_mission_id.is_empty() or _completed_ids.has(_active_mission_id):
		return
	var obj: Dictionary = _get_active_objective()
	if obj.is_empty():
		return

	var obj_type: String = str(obj.get("type", "reach"))
	if obj_type == "talk_or_reach":
		var target_npc: String = str(obj.get("target_npc_id", ""))
		if not target_npc.is_empty() and npc_id == target_npc:
			_complete_current_objective()
	elif obj_type == "talk_citizens" or obj_type == "discover_citizens":
		var target_cnt: int = maxi(int(obj.get("target_count", 5)), 1)
		if _get_effective_citizen_count() >= target_cnt:
			_complete_current_objective()


func _complete_current_objective() -> void:
	if _active_mission_id.is_empty() or not _missions_by_id.has(_active_mission_id):
		return
	var mid: String = _active_mission_id
	var m: Dictionary = _missions_by_id[mid] as Dictionary
	var objs: Array = m.get("objectives", []) as Array
	var cur_idx: int = int(_objective_index_by_mission.get(mid, 0))
	var next_idx: int = cur_idx + 1

	if next_idx < objs.size():
		_objective_index_by_mission[mid] = next_idx
		_update_beacon_placement()
		_refresh_tracker_ui()
		objective_updated.emit(mid, next_idx, (objs[next_idx] as Dictionary).duplicate(true))
		return

	# Final objective done -> complete entire mission
	_completed_ids[mid] = true
	var reward: int = int(m.get("reward_usd", 0))
	_wallet_usd += reward
	wallet_changed.emit(_wallet_usd, reward)
	mission_completed.emit(mid, reward, _wallet_usd)

	var m_title: String = str(m.get("title", "Mission"))
	var m_msg: String = str(m.get("completion_message", "Mission accomplished."))
	_show_completion_banner(m_title, reward, m_msg)

	# Auto-advance to the next incomplete mission (Main Story prioritized)
	var next_mission_id: String = _find_next_incomplete_mission_id()
	if not next_mission_id.is_empty():
		set_active_mission(next_mission_id)
	else:
		_active_mission_id = ""
		_update_beacon_placement()
		_refresh_tracker_ui()
		if _is_journal_open:
			_rebuild_journal_list()


func _find_next_incomplete_mission_id() -> String:
	for m: Dictionary in _missions:
		var mid: String = str(m.get("id", ""))
		if str(m.get("type", "side")) == "main" and not _completed_ids.has(mid):
			return mid
	for m: Dictionary in _missions:
		var mid: String = str(m.get("id", ""))
		if not _completed_ids.has(mid):
			return mid
	return ""


# =============================================================================
# 3D GOLDEN BEACON RING & VERTICAL LIGHT PILLAR
# =============================================================================

func _build_3d_beacon() -> void:
	if _beacon_root != null and is_instance_valid(_beacon_root):
		return

	_beacon_root = Node3D.new()
	_beacon_root.name = "ActiveMissionBeacon"
	_beacon_root.visible = false
	add_child(_beacon_root)

	# Glowing golden ring material
	_beacon_ring_mat = StandardMaterial3D.new()
	_beacon_ring_mat.albedo_color = Color(1.0, 0.84, 0.32, 0.92)
	_beacon_ring_mat.emission_enabled = true
	_beacon_ring_mat.emission = Color(1.0, 0.78, 0.22, 1.0)
	_beacon_ring_mat.emission_energy_multiplier = 2.6
	_beacon_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beacon_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Soft translucent vertical light pillar material
	_beacon_pillar_mat = StandardMaterial3D.new()
	_beacon_pillar_mat.albedo_color = Color(1.0, 0.82, 0.30, 0.14)
	_beacon_pillar_mat.emission_enabled = true
	_beacon_pillar_mat.emission = Color(1.0, 0.80, 0.26, 1.0)
	_beacon_pillar_mat.emission_energy_multiplier = 1.4
	_beacon_pillar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beacon_pillar_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beacon_pillar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_pillar_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beacon_pillar_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	# 1. Outer ground ring
	var outer_torus := TorusMesh.new()
	outer_torus.inner_radius = 1.18
	outer_torus.outer_radius = 1.38
	outer_torus.rings = 32
	outer_torus.ring_segments = 12
	_beacon_outer_ring = MeshInstance3D.new()
	_beacon_outer_ring.name = "OuterGoldenRing"
	_beacon_outer_ring.mesh = outer_torus
	_beacon_outer_ring.position = Vector3(0.0, 0.08, 0.0)
	_beacon_outer_ring.material_override = _beacon_ring_mat
	_beacon_outer_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_root.add_child(_beacon_outer_ring)

	# 2. Inner rotating ground ring
	var inner_torus := TorusMesh.new()
	inner_torus.inner_radius = 0.68
	inner_torus.outer_radius = 0.80
	inner_torus.rings = 24
	inner_torus.ring_segments = 10
	_beacon_inner_ring = MeshInstance3D.new()
	_beacon_inner_ring.name = "InnerGoldenRing"
	_beacon_inner_ring.mesh = inner_torus
	_beacon_inner_ring.position = Vector3(0.0, 0.14, 0.0)
	_beacon_inner_ring.material_override = _beacon_ring_mat
	_beacon_inner_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_root.add_child(_beacon_inner_ring)

	# 3. Subtle vertical golden light pillar (18m tall)
	var pillar_cyl := CylinderMesh.new()
	pillar_cyl.top_radius = 0.44
	pillar_cyl.bottom_radius = 0.72
	pillar_cyl.height = 18.0
	pillar_cyl.radial_segments = 24
	pillar_cyl.cap_top = false
	pillar_cyl.cap_bottom = false
	_beacon_pillar = MeshInstance3D.new()
	_beacon_pillar.name = "GoldenLightPillar"
	_beacon_pillar.mesh = pillar_cyl
	_beacon_pillar.position = Vector3(0.0, 9.05, 0.0)
	_beacon_pillar.material_override = _beacon_pillar_mat
	_beacon_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_root.add_child(_beacon_pillar)

	# 4. Floating golden diamond chevron at eye-above-head height
	var chevron_mesh := PrismMesh.new()
	chevron_mesh.size = Vector3(0.55, 0.65, 0.55)
	_beacon_chevron = MeshInstance3D.new()
	_beacon_chevron.name = "FloatingChevron"
	_beacon_chevron.mesh = chevron_mesh
	_beacon_chevron.position = Vector3(0.0, 2.65, 0.0)
	_beacon_chevron.rotation_degrees = Vector3(180.0, 0.0, 0.0)
	_beacon_chevron.material_override = _beacon_ring_mat
	_beacon_chevron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_root.add_child(_beacon_chevron)

	# 5. Soft warm golden OmniLight3D for ground glow
	_beacon_light = OmniLight3D.new()
	_beacon_light.name = "BeaconGlowLight"
	_beacon_light.position = Vector3(0.0, 1.35, 0.0)
	_beacon_light.light_color = Color(1.0, 0.82, 0.34)
	_beacon_light.light_energy = 1.6
	_beacon_light.omni_range = 6.5
	_beacon_light.omni_attenuation = 1.4
	_beacon_light.shadow_enabled = false
	_beacon_root.add_child(_beacon_light)


func _update_beacon_placement() -> void:
	if _beacon_root == null or not is_instance_valid(_beacon_root):
		return
	var obj: Dictionary = _get_active_objective()
	if not enable_3d_beacon or obj.is_empty():
		_beacon_root.visible = false
		return
	var target_pos: Vector3 = _get_active_waypoint_world_pos()
	_beacon_root.position = target_pos
	_beacon_root.visible = true


func _animate_beacon(dt: float) -> void:
	if _beacon_root == null or not is_instance_valid(_beacon_root) or not _beacon_root.visible:
		return

	# Keep beacon synced to moving Hero NPCs if applicable
	var obj: Dictionary = _get_active_objective()
	if not obj.is_empty() and not str(obj.get("target_npc_id", "")).is_empty():
		_beacon_root.position = _get_active_waypoint_world_pos()

	var pulse: float = 0.5 + 0.5 * sin(_sim_time * 3.2)
	if _beacon_outer_ring != null:
		var s: float = 0.96 + 0.08 * pulse
		_beacon_outer_ring.scale = Vector3(s, 1.0, s)
	if _beacon_inner_ring != null:
		_beacon_inner_ring.rotate_y(dt * 1.4)
		var s2: float = 1.04 - 0.07 * pulse
		_beacon_inner_ring.scale = Vector3(s2, 1.0, s2)
	if _beacon_chevron != null:
		_beacon_chevron.position.y = 2.65 + 0.24 * sin(_sim_time * 2.8)
		_beacon_chevron.rotate_y(dt * 1.8)
	if _beacon_pillar_mat != null:
		_beacon_pillar_mat.albedo_color = Color(1.0, 0.82, 0.30, 0.10 + 0.07 * pulse)
	if _beacon_light != null:
		_beacon_light.light_energy = 1.3 + 0.6 * pulse


# =============================================================================
# HUD TRACKER, COMPLETION BANNER & MISSION JOURNAL ([J])
# =============================================================================

func _build_hud_and_journal() -> void:
	if _hud_layer != null and is_instance_valid(_hud_layer):
		return

	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "HarareMissionsHUD"
	_hud_layer.layer = HUD_LAYER_INDEX
	add_child(_hud_layer)

	_hud_root = Control.new()
	_hud_root.name = "Root"
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_hud_root)

	_build_top_left_tracker()
	_build_completion_banner()
	_build_journal_overlay()


func _build_top_left_tracker() -> void:
	_tracker_panel = PanelContainer.new()
	_tracker_panel.name = "ActiveMissionTracker"
	_tracker_panel.anchor_left = 0.0
	_tracker_panel.anchor_top = 0.0
	_tracker_panel.anchor_right = 0.0
	_tracker_panel.anchor_bottom = 0.0
	_tracker_panel.offset_left = 18.0
	_tracker_panel.offset_top = 18.0
	_tracker_panel.offset_right = 384.0
	_tracker_panel.offset_bottom = 136.0
	_tracker_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GLASS_DARK, COLOR_AMBER_BORDER, 10, 14, 10))
	_hud_root.add_child(_tracker_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker_panel.add_child(vbox)

	# Row 1: Mission Type Badge + Wallet Counter
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_row)

	_tracker_badge_panel = PanelContainer.new()
	_tracker_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker_badge_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_AMBER_SOFT, COLOR_AMBER_BORDER, 5, 8, 2))
	top_row.add_child(_tracker_badge_panel)

	_tracker_badge_label = Label.new()
	_tracker_badge_label.text = "MAIN STORY"
	_tracker_badge_label.add_theme_font_size_override("font_size", 11)
	_tracker_badge_label.add_theme_color_override("font_color", COLOR_AMBER_BRIGHT)
	_tracker_badge_panel.add_child(_tracker_badge_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(spacer)

	var wallet_pill := PanelContainer.new()
	wallet_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet_pill.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GREEN_SOFT, COLOR_GREEN_CASH, 5, 8, 2))
	top_row.add_child(wallet_pill)

	_tracker_wallet_label = Label.new()
	_tracker_wallet_label.text = "$0 USD"
	_tracker_wallet_label.add_theme_font_size_override("font_size", 12)
	_tracker_wallet_label.add_theme_color_override("font_color", COLOR_GREEN_CASH)
	wallet_pill.add_child(_tracker_wallet_label)

	# Row 2: MISSION: <Title>
	_tracker_title_label = Label.new()
	_tracker_title_label.text = "MISSION: First Contact at Joina Plaza"
	_tracker_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tracker_title_label.add_theme_font_size_override("font_size", 15)
	_tracker_title_label.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	vbox.add_child(_tracker_title_label)

	# Row 3: Objective text
	_tracker_objective_label = Label.new()
	_tracker_objective_label.text = "Meet Aria Blake at Joina City Main Plaza"
	_tracker_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tracker_objective_label.add_theme_font_size_override("font_size", 13)
	_tracker_objective_label.add_theme_color_override("font_color", COLOR_TEXT_WARM)
	vbox.add_child(_tracker_objective_label)

	# Row 4: Distance + [J] Journal hint
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 8)
	bottom_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(bottom_row)

	_tracker_distance_label = Label.new()
	_tracker_distance_label.text = "0m"
	_tracker_distance_label.add_theme_font_size_override("font_size", 13)
	_tracker_distance_label.add_theme_color_override("font_color", COLOR_AMBER_GOLD)
	bottom_row.add_child(_tracker_distance_label)

	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_row.add_child(spacer2)

	_tracker_hint_label = Label.new()
	_tracker_hint_label.text = "[J] Journal  |  [Shift+J] Next"
	_tracker_hint_label.add_theme_font_size_override("font_size", 11)
	_tracker_hint_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	bottom_row.add_child(_tracker_hint_label)


func _build_completion_banner() -> void:
	_banner_panel = PanelContainer.new()
	_banner_panel.name = "MissionCompleteBanner"
	_banner_panel.anchor_left = 0.5
	_banner_panel.anchor_top = 0.0
	_banner_panel.anchor_right = 0.5
	_banner_panel.anchor_bottom = 0.0
	_banner_panel.offset_left = -250.0
	_banner_panel.offset_top = 74.0
	_banner_panel.offset_right = 250.0
	_banner_panel.offset_bottom = 176.0
	_banner_panel.visible = false
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GLASS_DEEP, COLOR_AMBER_BRIGHT, 12, 20, 14))
	_hud_root.add_child(_banner_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(vbox)

	_banner_header_label = Label.new()
	_banner_header_label.text = "MISSION COMPLETE  +$150"
	_banner_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_header_label.add_theme_font_size_override("font_size", 22)
	_banner_header_label.add_theme_color_override("font_color", COLOR_AMBER_BRIGHT)
	vbox.add_child(_banner_header_label)

	_banner_title_label = Label.new()
	_banner_title_label.text = "First Contact at Joina Plaza"
	_banner_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title_label.add_theme_font_size_override("font_size", 14)
	_banner_title_label.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	vbox.add_child(_banner_title_label)

	_banner_message_label = Label.new()
	_banner_message_label.text = ""
	_banner_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_message_label.add_theme_font_size_override("font_size", 12)
	_banner_message_label.add_theme_color_override("font_color", COLOR_TEXT_WARM)
	vbox.add_child(_banner_message_label)


func _build_journal_overlay() -> void:
	_journal_scrim = ColorRect.new()
	_journal_scrim.name = "MissionJournalOverlay"
	_journal_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_journal_scrim.color = COLOR_SCRIM
	_journal_scrim.visible = false
	_journal_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud_root.add_child(_journal_scrim)

	_journal_panel = PanelContainer.new()
	_journal_panel.name = "JournalPanel"
	_journal_panel.anchor_left = 0.5
	_journal_panel.anchor_top = 0.5
	_journal_panel.anchor_right = 0.5
	_journal_panel.anchor_bottom = 0.5
	_journal_panel.offset_left = -380.0
	_journal_panel.offset_top = -270.0
	_journal_panel.offset_right = 380.0
	_journal_panel.offset_bottom = 270.0
	_journal_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GLASS_DEEP, COLOR_AMBER_BORDER, 14, 22, 18))
	_journal_scrim.add_child(_journal_panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 12)
	_journal_panel.add_child(main_vbox)

	# Header bar
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	main_vbox.add_child(header)

	var title_vbox := VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_vbox)

	var header_title := Label.new()
	header_title.text = "HARARE MISSION JOURNAL"
	header_title.add_theme_font_size_override("font_size", 20)
	header_title.add_theme_color_override("font_color", COLOR_AMBER_BRIGHT)
	title_vbox.add_child(header_title)

	_journal_progress_label = Label.new()
	_journal_progress_label.text = "0 / 8 Missions Completed"
	_journal_progress_label.add_theme_font_size_override("font_size", 12)
	_journal_progress_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	title_vbox.add_child(_journal_progress_label)

	_journal_wallet_label = Label.new()
	_journal_wallet_label.text = "$0 USD"
	_journal_wallet_label.add_theme_font_size_override("font_size", 18)
	_journal_wallet_label.add_theme_color_override("font_color", COLOR_GREEN_CASH)
	header.add_child(_journal_wallet_label)

	var cycle_btn := Button.new()
	cycle_btn.text = "Cycle Next"
	cycle_btn.pressed.connect(func() -> void:
		cycle_active_mission()
	)
	header.add_child(cycle_btn)

	var close_btn := Button.new()
	close_btn.text = "Close [J]"
	close_btn.pressed.connect(func() -> void:
		close_journal()
	)
	header.add_child(close_btn)

	# Scrollable list of all 8 missions
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(scroll)

	_journal_list_vbox = VBoxContainer.new()
	_journal_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_journal_list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_journal_list_vbox)


func _rebuild_journal_list() -> void:
	if _journal_list_vbox == null or not is_instance_valid(_journal_list_vbox):
		return

	for ch: Node in _journal_list_vbox.get_children():
		_journal_list_vbox.remove_child(ch)
		ch.queue_free()

	_journal_wallet_label.text = "$%d USD" % _wallet_usd
	_journal_progress_label.text = "%d / %d Missions Completed  •  Click any mission to track" % [
		_completed_ids.size(),
		_missions.size(),
	]

	for m: Dictionary in _missions:
		var mid: String = str(m.get("id", ""))
		var title: String = str(m.get("title", ""))
		var mtype: String = str(m.get("type", "side"))
		var giver: String = str(m.get("giver", ""))
		var desc: String = str(m.get("description", ""))
		var reward: int = int(m.get("reward_usd", 0))
		var is_done: bool = _completed_ids.has(mid)
		var is_active: bool = (mid == _active_mission_id)

		var border_col: Color = COLOR_AMBER_BRIGHT if is_active else (COLOR_GREEN_CASH if is_done else Color(0.24, 0.30, 0.42, 0.7))
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GLASS_CARD, border_col, 8, 12, 10))
		_journal_list_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 3)
		row.add_child(info_vbox)

		var tag_str: String = "MAIN STORY" if mtype == "main" else "SIDE HUSTLE"
		var status_str: String = "COMPLETED" if is_done else ("ACTIVE" if is_active else "AVAILABLE")
		var top_lbl := Label.new()
		top_lbl.text = "[%s]  %s  •  +$%d" % [tag_str, title, reward]
		top_lbl.add_theme_font_size_override("font_size", 14)
		top_lbl.add_theme_color_override("font_color", COLOR_GREEN_CASH if is_done else (COLOR_AMBER_BRIGHT if is_active else COLOR_TEXT_MAIN))
		info_vbox.add_child(top_lbl)

		var meta_lbl := Label.new()
		meta_lbl.text = "Giver: %s  |  Status: %s" % [giver, status_str]
		meta_lbl.add_theme_font_size_override("font_size", 11)
		meta_lbl.add_theme_color_override("font_color", COLOR_TEAL_ACCENT if mtype == "side" else COLOR_AMBER_GOLD)
		info_vbox.add_child(meta_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = desc
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
		info_vbox.add_child(desc_lbl)

		var action_btn := Button.new()
		action_btn.custom_minimum_size = Vector2(96.0, 34.0)
		if is_done:
			action_btn.text = "Done"
			action_btn.disabled = true
		elif is_active:
			action_btn.text = "Tracking"
			action_btn.disabled = true
		else:
			action_btn.text = "Track"
			var captured_id: String = mid
			action_btn.pressed.connect(func() -> void:
				set_active_mission(captured_id)
				close_journal()
			)
		row.add_child(action_btn)


func _refresh_tracker_ui() -> void:
	if _tracker_panel == null or not is_instance_valid(_tracker_panel):
		return

	_tracker_wallet_label.text = "$%d USD" % _wallet_usd

	if _active_mission_id.is_empty() or not _missions_by_id.has(_active_mission_id):
		_tracker_badge_label.text = "ALL COMPLETE"
		_tracker_badge_label.add_theme_color_override("font_color", COLOR_GREEN_CASH)
		_tracker_badge_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GREEN_SOFT, COLOR_GREEN_CASH, 5, 8, 2))
		_tracker_title_label.text = "MISSION: Harare CBD Cleared"
		_tracker_objective_label.text = "All %d missions completed. Explore Harare freely!" % _missions.size()
		_tracker_distance_label.text = "100%"
		return

	var m: Dictionary = _missions_by_id[_active_mission_id] as Dictionary
	var mtype: String = str(m.get("type", "side"))
	if mtype == "main":
		_tracker_badge_label.text = "MAIN STORY"
		_tracker_badge_label.add_theme_color_override("font_color", COLOR_AMBER_BRIGHT)
		_tracker_badge_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_AMBER_SOFT, COLOR_AMBER_BORDER, 5, 8, 2))
	else:
		_tracker_badge_label.text = "SIDE HUSTLE"
		_tracker_badge_label.add_theme_color_override("font_color", COLOR_TEAL_ACCENT)
		_tracker_badge_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_TEAL_SOFT, COLOR_TEAL_ACCENT, 5, 8, 2))

	_tracker_title_label.text = "MISSION: %s" % str(m.get("title", ""))

	var obj: Dictionary = _get_active_objective()
	if not obj.is_empty():
		var obj_text: String = str(obj.get("text", ""))
		var obj_type: String = str(obj.get("type", "reach"))
		if obj_type == "talk_citizens" or obj_type == "discover_citizens":
			var target_cnt: int = maxi(int(obj.get("target_count", 5)), 1)
			var cur_cnt: int = mini(_get_effective_citizen_count(), target_cnt)
			obj_text = "%s (%d/%d)" % [obj_text, cur_cnt, target_cnt]
		else:
			var objs: Array = m.get("objectives", []) as Array
			if objs.size() > 1:
				var step_idx: int = int(_objective_index_by_mission.get(_active_mission_id, 0)) + 1
				obj_text = "[%d/%d] %s" % [step_idx, objs.size(), obj_text]
		_tracker_objective_label.text = obj_text

	_update_live_distance_ui()


func _update_live_distance_ui() -> void:
	if _tracker_distance_label == null or not is_instance_valid(_tracker_distance_label):
		return
	var obj: Dictionary = _get_active_objective()
	if obj.is_empty():
		return
	var player_pos: Vector3 = _get_player_position()
	if player_pos == Vector3.INF:
		_tracker_distance_label.text = "--m"
		return
	var target_pos: Vector3 = _get_active_waypoint_world_pos()
	var dist_m: int = int(roundf(Vector2(player_pos.x, player_pos.z).distance_to(Vector2(target_pos.x, target_pos.z))))
	_tracker_distance_label.text = "%dm" % maxi(dist_m, 0)


func _show_completion_banner(title: String, reward_usd: int, message: String) -> void:
	if _banner_panel == null or not is_instance_valid(_banner_panel):
		return
	_banner_header_label.text = "MISSION COMPLETE  +$%d" % reward_usd
	_banner_title_label.text = title
	_banner_message_label.text = message
	_banner_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_banner_panel.visible = true
	_banner_timer = 0.0
	_banner_active = true


func _tick_completion_banner(dt: float) -> void:
	if not _banner_active or _banner_panel == null or not is_instance_valid(_banner_panel):
		return
	_banner_timer += dt
	var total_dur: float = BANNER_FADE_SECONDS + BANNER_HOLD_SECONDS + BANNER_FADE_SECONDS
	if _banner_timer <= BANNER_FADE_SECONDS:
		var a: float = clampf(_banner_timer / BANNER_FADE_SECONDS, 0.0, 1.0)
		_banner_panel.modulate = Color(1.0, 1.0, 1.0, a)
	elif _banner_timer <= BANNER_FADE_SECONDS + BANNER_HOLD_SECONDS:
		_banner_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	elif _banner_timer <= total_dur:
		var fade_t: float = (_banner_timer - (BANNER_FADE_SECONDS + BANNER_HOLD_SECONDS)) / BANNER_FADE_SECONDS
		_banner_panel.modulate = Color(1.0, 1.0, 1.0, clampf(1.0 - fade_t, 0.0, 1.0))
	else:
		_banner_panel.visible = false
		_banner_active = false


# =============================================================================
# HELPERS (SCENE AUTO-BINDING, GROUND SNAP & UI STYLE)
# =============================================================================

func _try_auto_bind_scene_nodes() -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	if _player == null or not is_instance_valid(_player):
		var players: Array[Node] = tree.get_nodes_in_group("player")
		for p: Node in players:
			if p is Node3D:
				_player = p as Node3D
				break
		if _player == null and tree.current_scene != null:
			var found_p: Node = _find_node_recursive(tree.current_scene, func(n: Node) -> bool:
				if not (n is Node3D):
					return false
				var nm: String = n.name.to_lower()
				return nm.contains("player") or n is CharacterBody3D
			)
			if found_p is Node3D:
				_player = found_p as Node3D

	if _crowd_manager == null or not is_instance_valid(_crowd_manager):
		if tree.current_scene != null:
			var found_cm: Node = _find_node_recursive(tree.current_scene, func(n: Node) -> bool:
				return n.has_method("get_nearest_interactable_npc") and n.has_signal("npc_discovered")
			)
			if found_cm != null:
				set_crowd_manager(found_cm)


func _find_node_recursive(root_node: Node, predicate: Callable) -> Node:
	if root_node == null:
		return null
	if bool(predicate.call(root_node)):
		return root_node
	for ch: Node in root_node.get_children():
		var hit: Node = _find_node_recursive(ch, predicate)
		if hit != null:
			return hit
	return null


func _get_player_position() -> Vector3:
	if _player != null and is_instance_valid(_player):
		return _player.global_position if _player.is_inside_tree() else _player.position
	if not is_inside_tree():
		return Vector3.INF
	var vp: Viewport = get_viewport()
	if vp != null:
		var cam: Camera3D = vp.get_camera_3d()
		if cam != null and is_instance_valid(cam):
			return cam.global_position
	return Vector3.INF


func _sample_ground_y(x: float, z: float) -> float:
	if _ground_height_fn.is_valid():
		return float(_ground_height_fn.call(x, z))
	if is_inside_tree() and get_world_3d() != null:
		var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		if space_state != null:
			var query := PhysicsRayQueryParameters3D.create(
				Vector3(x, 4.0, z),
				Vector3(x, -4.0, z),
				1
			)
			var hit: Dictionary = space_state.intersect_ray(query)
			if not hit.is_empty():
				return (hit["position"] as Vector3).y
	return 0.0


func _make_panel_style(
	bg_color: Color,
	border_color: Color,
	radius: int,
	pad_x: int,
	pad_y: int
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	return sb
