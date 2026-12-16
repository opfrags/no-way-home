extends Node
class_name Phase3Integration
## =============================================================================
## No Way Home — Phase3Integration (P3-10)
## Hooks Phase 3 managers (Act 2/3 missions, cutscenes, dynamic events,
## safehouses, and campaign progression) into GameBootstrap and its Phase 2
## core systems (MissionManager, CoopHUD, ZRPHeatManager, CharacterSwitcher).
## =============================================================================

signal phase3_ready(summary: Dictionary)
signal phase3_manager_hooked(manager_key: String, manager_node: Node)
signal act_changed(new_act: int)
signal dynamic_event_banner(event_id: String, title: String, district: String)
signal safehouse_state_changed(safehouse_id: String, unlocked: bool)
signal cutscene_state_changed(cutscene_id: String, is_playing: bool)

@export_group("Node Paths")
@export var game_bootstrap_path: NodePath = NodePath("..")
@export var act23_mission_manager_path: NodePath = NodePath("")
@export var cutscene_manager_path: NodePath = NodePath("")
@export var dynamic_event_manager_path: NodePath = NodePath("")
@export var safehouse_manager_path: NodePath = NodePath("")
@export var progression_manager_path: NodePath = NodePath("")

@export_group("Phase 3 Data Catalogs")
@export var act2_mission_catalog_path: String = "res://data/missions/act2_harare_missions.json"
@export var act3_mission_catalog_path: String = "res://data/missions/act3_harare_missions.json"
@export var auto_attach_on_ready: bool = true

const MANAGER_CANDIDATE_NAMES: Dictionary = {
	"act23_missions": ["Act23MissionManager", "Act2MissionHooks", "Act3MissionHooks", "Act2MissionManager", "CampaignMissionManager"],
	"cutscenes": ["CutsceneManager", "CutsceneDirector", "CinematicsManager"],
	"dynamic_events": ["DynamicEventManager", "HarareDynamicEvents", "WorldEventManager"],
	"safehouses": ["SafehouseManager", "HarareSafehouseManager"],
	"progression": ["ProgressionManager", "CampaignProgressionManager", "PlayerProgressionManager"],
}

var game_bootstrap: Node = null
var managers: Dictionary = {
	"act23_missions": null,
	"cutscenes": null,
	"dynamic_events": null,
	"safehouses": null,
	"progression": null,
}

var current_act: int = 1
var loaded_act2_missions: int = 0
var loaded_act3_missions: int = 0
var active_cutscene_id: String = ""
var unlocked_safehouses: PackedStringArray = PackedStringArray()
var completed_dynamic_events: PackedStringArray = PackedStringArray()
var is_initialized: bool = false


func _ready() -> void:
	if auto_attach_on_ready:
		var bootstrap := _resolve_bootstrap_node()
		if bootstrap != null:
			attach_to_bootstrap(bootstrap)
		else:
			_discover_managers(get_parent() if get_parent() != null else self)
			_wire_phase3_managers()
			is_initialized = true
			phase3_ready.emit(get_integration_status())


func attach_to_bootstrap(bootstrap: Node) -> bool:
	if bootstrap == null:
		return false
	game_bootstrap = bootstrap
	_discover_managers(bootstrap)
	_load_act23_mission_catalogs()
	_wire_bootstrap_signals()
	_wire_phase3_managers()
	is_initialized = true
	phase3_ready.emit(get_integration_status())
	return true


func register_manager(manager_key: String, manager_node: Node) -> bool:
	if not managers.has(manager_key) or manager_node == null:
		return false
	managers[manager_key] = manager_node
	phase3_manager_hooked.emit(manager_key, manager_node)
	_wire_single_manager(manager_key, manager_node)
	return true


func get_manager(manager_key: String) -> Node:
	return managers.get(manager_key, null)


func get_integration_status() -> Dictionary:
	var hooked: Dictionary = {}
	for key in managers.keys():
		hooked[key] = managers[key] != null
	return {
		"initialized": is_initialized,
		"bootstrap_attached": game_bootstrap != null,
		"current_act": current_act,
		"loaded_act2_missions": loaded_act2_missions,
		"loaded_act3_missions": loaded_act3_missions,
		"unlocked_safehouse_count": unlocked_safehouses.size(),
		"completed_dynamic_event_count": completed_dynamic_events.size(),
		"active_cutscene_id": active_cutscene_id,
		"managers": hooked,
	}


func set_current_act(new_act: int) -> void:
	var clamped := clampi(new_act, 1, 3)
	if clamped == current_act:
		return
	current_act = clamped
	act_changed.emit(current_act)
	var prog: Node = managers.get("progression", null)
	if prog != null and prog.has_method("set_act"):
		prog.call("set_act", current_act)
	_push_hud_objective("ACT %d UNLOCKED — HARARE" % current_act)


func serialize_state() -> Dictionary:
	return {
		"current_act": current_act,
		"unlocked_safehouses": Array(unlocked_safehouses),
		"completed_dynamic_events": Array(completed_dynamic_events),
	}


func deserialize_state(data: Dictionary) -> void:
	if data.has("current_act"):
		current_act = clampi(int(data["current_act"]), 1, 3)
	unlocked_safehouses = PackedStringArray()
	for sh in data.get("unlocked_safehouses", []):
		unlocked_safehouses.append(str(sh))
	completed_dynamic_events = PackedStringArray()
	for ev in data.get("completed_dynamic_events", []):
		completed_dynamic_events.append(str(ev))


func _resolve_bootstrap_node() -> Node:
	if not game_bootstrap_path.is_empty():
		var candidate := get_node_or_null(game_bootstrap_path)
		if candidate != null and (candidate.is_class("GameBootstrap") or candidate.has_method("_bootstrap_phase2_slice") or candidate.get("mission_manager") != null):
			return candidate
	var parent_node := get_parent()
	if parent_node != null and (parent_node.name == "GameBootstrap" or parent_node.get("mission_manager") != null):
		return parent_node
	if get_tree() != null:
		var grouped := get_tree().get_first_node_in_group("game_bootstrap")
		if grouped != null:
			return grouped
		var root := get_tree().current_scene
		if root != null and (root.name == "GameBootstrap" or root.get("mission_manager") != null):
			return root
	return null


func _discover_managers(search_root: Node) -> void:
	var explicit_paths: Dictionary = {
		"act23_missions": act23_mission_manager_path,
		"cutscenes": cutscene_manager_path,
		"dynamic_events": dynamic_event_manager_path,
		"safehouses": safehouse_manager_path,
		"progression": progression_manager_path,
	}
	for key in explicit_paths.keys():
		var path: NodePath = explicit_paths[key]
		if not path.is_empty():
			var node := get_node_or_null(path)
			if node != null:
				managers[key] = node
				phase3_manager_hooked.emit(key, node)
				continue
		if managers[key] != null:
			continue
		var found := _find_manager_by_names(search_root, MANAGER_CANDIDATE_NAMES[key])
		if found == null:
			found = _find_manager_by_names(self, MANAGER_CANDIDATE_NAMES[key])
		if found != null:
			managers[key] = found
			phase3_manager_hooked.emit(key, found)


func _find_manager_by_names(root: Node, names: Array) -> Node:
	if root == null:
		return null
	for candidate_name in names:
		var direct := root.get_node_or_null(NodePath(str(candidate_name)))
		if direct != null:
			return direct
		var recursive := root.find_child(str(candidate_name), true, false)
		if recursive != null:
			return recursive
	return null


func _load_act23_mission_catalogs() -> void:
	var act23_mgr: Node = managers.get("act23_missions", null)
	if act23_mgr != null and act23_mgr.has_method("load_act_catalogs"):
		var counts = act23_mgr.call("load_act_catalogs", act2_mission_catalog_path, act3_mission_catalog_path)
		if typeof(counts) == TYPE_DICTIONARY:
			loaded_act2_missions = int(counts.get("act2", 0))
			loaded_act3_missions = int(counts.get("act3", 0))
			return

	var mission_mgr := _get_bootstrap_mission_manager()
	if mission_mgr == null:
		return

	loaded_act2_missions = _append_mission_json(mission_mgr, act2_mission_catalog_path)
	loaded_act3_missions = _append_mission_json(mission_mgr, act3_mission_catalog_path)


func _append_mission_json(mission_mgr: Node, json_path: String) -> int:
	if json_path == "" or not FileAccess.file_exists(json_path):
		return 0
	var raw := FileAccess.get_file_as_string(json_path)
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("missions"):
		return 0
	var incoming: Array = parsed["missions"]
	var catalog = mission_mgr.get("missions_catalog")
	if typeof(catalog) != TYPE_ARRAY:
		return 0
	var existing_ids: Dictionary = {}
	for entry in catalog:
		if typeof(entry) == TYPE_DICTIONARY:
			existing_ids[str(entry.get("id", ""))] = true
	var added := 0
	for mission in incoming:
		if typeof(mission) != TYPE_DICTIONARY:
			continue
		var mid := str(mission.get("id", ""))
		if mid != "" and not existing_ids.has(mid):
			catalog.append(mission)
			existing_ids[mid] = true
			added += 1
	mission_mgr.set("missions_catalog", catalog)
	return added


func _wire_bootstrap_signals() -> void:
	var mission_mgr := _get_bootstrap_mission_manager()
	if mission_mgr != null:
		_connect_if_exists(mission_mgr, "mission_started", _on_mission_started)
		_connect_if_exists(mission_mgr, "mission_completed", _on_mission_completed)
		_connect_if_exists(mission_mgr, "stage_advanced", _on_stage_advanced)

	var heat_mgr := _get_bootstrap_heat_manager()
	if heat_mgr != null:
		_connect_if_exists(heat_mgr, "heat_level_changed", _on_heat_level_changed)


func _wire_phase3_managers() -> void:
	for key in managers.keys():
		var mgr: Node = managers[key]
		if mgr != null:
			_wire_single_manager(key, mgr)


func _wire_single_manager(manager_key: String, mgr: Node) -> void:
	match manager_key:
		"act23_missions":
			_connect_if_exists(mgr, "act_unlocked", _on_act_unlocked)
			_connect_if_exists(mgr, "mission_completed", _on_mission_completed)
		"cutscenes":
			_connect_if_exists(mgr, "cutscene_started", _on_cutscene_started)
			_connect_if_exists(mgr, "cutscene_finished", _on_cutscene_finished)
		"dynamic_events":
			_connect_if_exists(mgr, "event_triggered", _on_dynamic_event_triggered)
			_connect_if_exists(mgr, "event_completed", _on_dynamic_event_completed)
		"safehouses":
			_connect_if_exists(mgr, "safehouse_unlocked", _on_safehouse_unlocked)
			_connect_if_exists(mgr, "safehouse_entered", _on_safehouse_entered)
		"progression":
			_connect_if_exists(mgr, "act_progressed", _on_act_unlocked)
			_connect_if_exists(mgr, "rank_up", _on_progression_rank_up)


func _connect_if_exists(target: Object, signal_name: String, callback: Callable) -> void:
	if target == null or not target.has_signal(signal_name):
		return
	if not target.is_connected(signal_name, callback):
		target.connect(signal_name, callback)


func _get_bootstrap_mission_manager() -> Node:
	if game_bootstrap == null:
		return null
	var mgr = game_bootstrap.get("mission_manager")
	return mgr if mgr is Node else game_bootstrap.get_node_or_null("MissionManager")


func _get_bootstrap_hud() -> Node:
	if game_bootstrap == null:
		return null
	var hud = game_bootstrap.get("coop_hud")
	return hud if hud is Node else game_bootstrap.get_node_or_null("CoopHUD")


func _get_bootstrap_heat_manager() -> Node:
	if game_bootstrap == null:
		return null
	var heat = game_bootstrap.get("zrp_heat_manager")
	return heat if heat is Node else game_bootstrap.get_node_or_null("ZRPHeatManager")


func _push_hud_objective(text: String) -> void:
	var hud := _get_bootstrap_hud()
	if hud != null and hud.has_method("set_objective_text"):
		hud.call("set_objective_text", text)


func _push_hud_district(district_name: String) -> void:
	var hud := _get_bootstrap_hud()
	if hud != null and district_name != "" and hud.has_method("set_district_name"):
		hud.call("set_district_name", district_name)


func _on_mission_started(mission_id: String, _title: String = "") -> void:
	var cutscenes: Node = managers.get("cutscenes", null)
	if cutscenes != null and cutscenes.has_method("play_for_mission"):
		cutscenes.call("play_for_mission", mission_id, "intro")
	if mission_id.begins_with("M2") or mission_id.begins_with("ACT2"):
		set_current_act(max(current_act, 2))
	elif mission_id.begins_with("M3") or mission_id.begins_with("ACT3"):
		set_current_act(3)


func _on_mission_completed(mission_id: String) -> void:
	var prog: Node = managers.get("progression", null)
	if prog != null and prog.has_method("record_mission_completed"):
		prog.call("record_mission_completed", mission_id)
	var cutscenes: Node = managers.get("cutscenes", null)
	if cutscenes != null and cutscenes.has_method("play_for_mission"):
		cutscenes.call("play_for_mission", mission_id, "outro")


func _on_stage_advanced(_mission_id: String, _stage_index: int, _objective: String, waypoint: Vector3) -> void:
	var events_mgr: Node = managers.get("dynamic_events", null)
	if events_mgr != null and events_mgr.has_method("notify_player_waypoint"):
		events_mgr.call("notify_player_waypoint", waypoint)


func _on_heat_level_changed(new_level: int) -> void:
	var events_mgr: Node = managers.get("dynamic_events", null)
	if events_mgr != null and events_mgr.has_method("set_heat_level"):
		events_mgr.call("set_heat_level", new_level)


func _on_act_unlocked(new_act: int) -> void:
	set_current_act(new_act)


func _on_cutscene_started(cutscene_id: String) -> void:
	active_cutscene_id = cutscene_id
	cutscene_state_changed.emit(cutscene_id, true)
	var hud := _get_bootstrap_hud()
	if hud != null and hud is CanvasLayer:
		hud.visible = false


func _on_cutscene_finished(cutscene_id: String) -> void:
	if active_cutscene_id == cutscene_id:
		active_cutscene_id = ""
	cutscene_state_changed.emit(cutscene_id, false)
	var hud := _get_bootstrap_hud()
	if hud != null and hud is CanvasLayer:
		hud.visible = true


func _on_dynamic_event_triggered(event_id: String, title: String, district: String = "") -> void:
	dynamic_event_banner.emit(event_id, title, district)
	_push_hud_objective("EVENT: %s" % title)
	if district != "":
		_push_hud_district(district)


func _on_dynamic_event_completed(event_id: String, _reward: int = 0) -> void:
	if not completed_dynamic_events.has(event_id):
		completed_dynamic_events.append(event_id)
	var prog: Node = managers.get("progression", null)
	if prog != null and prog.has_method("record_dynamic_event_completed"):
		prog.call("record_dynamic_event_completed", event_id)


func _on_safehouse_unlocked(safehouse_id: String) -> void:
	if not unlocked_safehouses.has(safehouse_id):
		unlocked_safehouses.append(safehouse_id)
	safehouse_state_changed.emit(safehouse_id, true)
	var prog: Node = managers.get("progression", null)
	if prog != null and prog.has_method("record_safehouse_unlocked"):
		prog.call("record_safehouse_unlocked", safehouse_id)


func _on_safehouse_entered(safehouse_id: String, district: String = "") -> void:
	var heat_mgr := _get_bootstrap_heat_manager()
	if heat_mgr != null and heat_mgr.has_method("clear_heat"):
		heat_mgr.call("clear_heat")
	elif heat_mgr != null and heat_mgr.has_method("set_heat_level"):
		heat_mgr.call("set_heat_level", 0)
	if district != "":
		_push_hud_district("%s — SAFEHOUSE" % district)
	_push_hud_objective("SAFEHOUSE: %s" % safehouse_id.replace("_", " ").to_upper())


func _on_progression_rank_up(new_rank: int, title: String = "") -> void:
	var label := title if title != "" else ("Rank %d" % new_rank)
	_push_hud_objective("CREW RANK UP: %s" % label)
