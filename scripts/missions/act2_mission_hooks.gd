extends Node
class_name Act2MissionHooks
## =============================================================================
## No Way Home — Act2MissionHooks (P3-01)
## Handles Act 2 Harare story mission triggers (Avondale, Highfield, Southerton,
## Borrowdale), armored convoy ambush states, and syndicate betrayal flags.
## =============================================================================

signal act2_hook_triggered(mission_id: String, stage_index: int, hook_id: String, payload: Dictionary)
signal convoy_ambush_started(convoy_id: String, config: Dictionary)
signal convoy_escort_destroyed(convoy_id: String, remaining_escorts: int)
signal convoy_ambush_completed(convoy_id: String, outcome: String)
signal syndicate_betrayal_triggered(flag_id: String, faction_id: String, total_betrayals: int)
signal act2_climax_unlocked(active_flags: PackedStringArray)

const FLAG_ZRP_MOLE_EXPOSED := "zrp_internal_mole_exposed"
const FLAG_MBARE_AMBUSH := "mbare_syndicate_ambush_confirmed"
const FLAG_CBD_FIXERS_CUT := "cbd_fixers_comms_cut"
const FLAG_BORROWDALE_OPEN_WAR := "borrowdale_brokers_open_war"

enum ConvoyState {
	INACTIVE,
	STAGED,
	ACTIVE,
	NEUTRALIZED,
	ESCAPED,
}

@export var act2_catalog_path: String = "res://data/missions/act2_harare_missions.json"
@export var default_betrayal_rep_penalty: int = -35
@export var climax_betrayal_threshold: int = 3

var mission_manager: Node = null
var heat_manager: Node = null
var faction_manager: Node = null

var _missions_by_id: Dictionary = {}
var _triggered_hooks: PackedStringArray = PackedStringArray()
var _active_convoys: Dictionary = {}
var _betrayal_flags: Dictionary = {}
var _climax_notified: bool = false


func _ready() -> void:
	load_act2_metadata(act2_catalog_path)


func load_act2_metadata(json_path: String = act2_catalog_path) -> int:
	_missions_by_id.clear()
	if not FileAccess.file_exists(json_path):
		return 0
	var raw := FileAccess.get_file_as_string(json_path)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("missions"):
		return 0
	for entry in parsed["missions"]:
		if typeof(entry) == TYPE_DICTIONARY and entry.has("id"):
			_missions_by_id[str(entry["id"])] = entry
	return _missions_by_id.size()


func bind_managers(p_mission_manager: Node, p_heat_manager: Node = null, p_faction_manager: Node = null) -> void:
	if mission_manager != null:
		if mission_manager.has_signal("mission_started") and mission_manager.is_connected("mission_started", _on_mission_started):
			mission_manager.disconnect("mission_started", _on_mission_started)
		if mission_manager.has_signal("stage_advanced") and mission_manager.is_connected("stage_advanced", _on_stage_advanced):
			mission_manager.disconnect("stage_advanced", _on_stage_advanced)
		if mission_manager.has_signal("mission_completed") and mission_manager.is_connected("mission_completed", _on_mission_completed):
			mission_manager.disconnect("mission_completed", _on_mission_completed)

	mission_manager = p_mission_manager
	heat_manager = p_heat_manager
	faction_manager = p_faction_manager

	if mission_manager != null:
		if mission_manager.has_signal("mission_started"):
			mission_manager.connect("mission_started", _on_mission_started)
		if mission_manager.has_signal("stage_advanced"):
			mission_manager.connect("stage_advanced", _on_stage_advanced)
		if mission_manager.has_signal("mission_completed"):
			mission_manager.connect("mission_completed", _on_mission_completed)


func _on_mission_started(mission_id: String, _title: String) -> void:
	if not _missions_by_id.has(mission_id):
		return
	var mission_data: Dictionary = _missions_by_id[mission_id]
	var stages: Array = mission_data.get("stages", [])
	for st in stages:
		if typeof(st) == TYPE_DICTIONARY and st.has("convoy_id"):
			var cid := str(st["convoy_id"])
			if not _active_convoys.has(cid):
				_active_convoys[cid] = {
					"convoy_id": cid,
					"mission_id": mission_id,
					"state": ConvoyState.STAGED,
					"escorts_total": int(st.get("escort_count", 3)),
					"escorts_remaining": int(st.get("escort_count", 3)),
					"armor_level": int(st.get("armor_level", 2)),
					"lead_hijacked": false,
					"origin": Vector3.ZERO,
				}


func _on_stage_advanced(mission_id: String, stage_index: int, _objective: String, waypoint: Vector3) -> void:
	if not _missions_by_id.has(mission_id):
		return
	var mission_data: Dictionary = _missions_by_id[mission_id]
	var stages: Array = mission_data.get("stages", [])
	if stage_index < 0 or stage_index >= stages.size():
		return
	var stage: Dictionary = stages[stage_index]
	var hook_id := str(stage.get("hook_id", ""))
	if hook_id.is_empty():
		return
	trigger_mission_hook(mission_id, stage_index, hook_id, stage, waypoint)


func _on_mission_completed(mission_id: String) -> void:
	if not _missions_by_id.has(mission_id):
		return
	var mission_data: Dictionary = _missions_by_id[mission_id]
	var impacts: Dictionary = mission_data.get("faction_impacts", {})
	if faction_manager != null and faction_manager.has_method("adjust_reputation"):
		for faction_id in impacts.keys():
			faction_manager.call("adjust_reputation", str(faction_id), int(impacts[faction_id]))


func trigger_mission_hook(
	mission_id: String,
	stage_index: int,
	hook_id: String,
	stage_data: Dictionary = {},
	waypoint: Vector3 = Vector3.ZERO
) -> Dictionary:
	var hook_key := "%s:%d:%s" % [mission_id, stage_index, hook_id]
	if not _triggered_hooks.has(hook_key):
		_triggered_hooks.append(hook_key)

	var payload: Dictionary = {
		"mission_id": mission_id,
		"stage_index": stage_index,
		"hook_id": hook_id,
		"district": str(stage_data.get("district", "")),
		"waypoint": waypoint,
	}

	if stage_data.has("convoy_id"):
		var cid := str(stage_data["convoy_id"])
		var escorts := int(stage_data.get("escort_count", 3))
		var armor := int(stage_data.get("armor_level", 2))
		var heat_sev := int(stage_data.get("heat_severity", 2))
		payload["convoy"] = start_convoy_ambush(cid, waypoint, escorts, armor, heat_sev, mission_id)
	elif stage_data.has("heat_severity") and heat_manager != null and heat_manager.has_method("report_offense"):
		heat_manager.call("report_offense", int(stage_data["heat_severity"]))

	if stage_data.has("betrayal_flag"):
		var flag_id := str(stage_data["betrayal_flag"])
		var faction_id := str(stage_data.get("betrayal_faction", ""))
		set_betrayal_flag(flag_id, faction_id, default_betrayal_rep_penalty)
		payload["betrayal_flag"] = flag_id

	act2_hook_triggered.emit(mission_id, stage_index, hook_id, payload)
	return payload


func check_trigger_proximity(actor_pos: Vector3, stage_waypoint: Vector3, trigger_radius_m: float = 25.0) -> bool:
	return actor_pos.distance_to(stage_waypoint) <= maxf(1.0, trigger_radius_m)


func start_convoy_ambush(
	convoy_id: String,
	origin: Vector3,
	escort_count: int = 3,
	armor_level: int = 2,
	heat_severity: int = 2,
	mission_id: String = ""
) -> Dictionary:
	var clamped_escorts := maxi(0, escort_count)
	var config: Dictionary = {
		"convoy_id": convoy_id,
		"mission_id": mission_id,
		"state": ConvoyState.ACTIVE,
		"escorts_total": clamped_escorts,
		"escorts_remaining": clamped_escorts,
		"armor_level": clampi(armor_level, 1, 5),
		"lead_hijacked": false,
		"origin": origin,
	}
	_active_convoys[convoy_id] = config

	if heat_severity > 0 and heat_manager != null and heat_manager.has_method("report_offense"):
		heat_manager.call("report_offense", heat_severity)

	convoy_ambush_started.emit(convoy_id, config)
	return config


func register_escort_destroyed(convoy_id: String) -> int:
	if not _active_convoys.has(convoy_id):
		return -1
	var convoy: Dictionary = _active_convoys[convoy_id]
	if int(convoy.get("state", ConvoyState.INACTIVE)) != ConvoyState.ACTIVE:
		return int(convoy.get("escorts_remaining", 0))
	var remaining := maxi(0, int(convoy.get("escorts_remaining", 0)) - 1)
	convoy["escorts_remaining"] = remaining
	convoy_escort_destroyed.emit(convoy_id, remaining)
	if remaining == 0 and bool(convoy.get("lead_hijacked", false)):
		_complete_convoy(convoy_id, ConvoyState.NEUTRALIZED, "neutralized_and_hijacked")
	return remaining


func hijack_convoy_lead(convoy_id: String) -> bool:
	if not _active_convoys.has(convoy_id):
		return false
	var convoy: Dictionary = _active_convoys[convoy_id]
	if int(convoy.get("state", ConvoyState.INACTIVE)) != ConvoyState.ACTIVE:
		return false
	convoy["lead_hijacked"] = true
	_complete_convoy(convoy_id, ConvoyState.NEUTRALIZED, "lead_hijacked")
	return true


func fail_convoy_ambush(convoy_id: String, reason: String = "convoy_escaped") -> void:
	if not _active_convoys.has(convoy_id):
		return
	var convoy: Dictionary = _active_convoys[convoy_id]
	if int(convoy.get("state", ConvoyState.INACTIVE)) != ConvoyState.ACTIVE:
		return
	_complete_convoy(convoy_id, ConvoyState.ESCAPED, reason)


func get_convoy_state(convoy_id: String) -> int:
	if not _active_convoys.has(convoy_id):
		return ConvoyState.INACTIVE
	return int(_active_convoys[convoy_id].get("state", ConvoyState.INACTIVE))


func _complete_convoy(convoy_id: String, final_state: int, outcome: String) -> void:
	var convoy: Dictionary = _active_convoys[convoy_id]
	convoy["state"] = final_state
	convoy_ambush_completed.emit(convoy_id, outcome)


func set_betrayal_flag(flag_id: String, source_faction: String = "", reputation_penalty: int = 0) -> void:
	if flag_id.is_empty():
		return
	var is_new := not _betrayal_flags.has(flag_id)
	_betrayal_flags[flag_id] = {
		"active": true,
		"faction_id": source_faction,
	}
	if is_new and not source_faction.is_empty() and reputation_penalty != 0:
		if faction_manager != null and faction_manager.has_method("adjust_reputation"):
			faction_manager.call("adjust_reputation", source_faction, reputation_penalty)

	var total := get_betrayal_severity()
	syndicate_betrayal_triggered.emit(flag_id, source_faction, total)

	if not _climax_notified and is_act2_betrayal_climax_unlocked():
		_climax_notified = true
		act2_climax_unlocked.emit(get_active_betrayal_flags())


func has_betrayal_flag(flag_id: String) -> bool:
	return _betrayal_flags.has(flag_id) and bool(_betrayal_flags[flag_id].get("active", false))


func get_active_betrayal_flags() -> PackedStringArray:
	var active := PackedStringArray()
	for flag_id in _betrayal_flags.keys():
		if bool(_betrayal_flags[flag_id].get("active", false)):
			active.append(str(flag_id))
	return active


func get_betrayal_severity() -> int:
	return get_active_betrayal_flags().size()


func is_act2_betrayal_climax_unlocked() -> bool:
	return get_betrayal_severity() >= climax_betrayal_threshold or has_betrayal_flag(FLAG_BORROWDALE_OPEN_WAR)


func export_save_state() -> Dictionary:
	return {
		"triggered_hooks": Array(_triggered_hooks),
		"betrayal_flags": _betrayal_flags.duplicate(true),
		"climax_notified": _climax_notified,
	}


func import_save_state(state: Dictionary) -> void:
	_triggered_hooks = PackedStringArray()
	for h in state.get("triggered_hooks", []):
		_triggered_hooks.append(str(h))
	_betrayal_flags = state.get("betrayal_flags", {}).duplicate(true)
	_climax_notified = bool(state.get("climax_notified", false))
