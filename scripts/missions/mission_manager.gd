extends Node
class_name MissionManager
## =============================================================================
## No Way Home — MissionManager (SYS-03)
## Multi-stage Harare story & heist mission runner with HarareGeo waypoints,
## interior/LockedDoorway triggers, and 2-player co-op objective sync.
## =============================================================================

signal mission_started(mission_id: String, title: String)
signal stage_advanced(mission_id: String, stage_index: int, objective: String, waypoint: Vector3)
signal mission_completed(mission_id: String)

var missions_catalog: Array = []
var active_mission: Dictionary = {}
var active_stage_index: int = -1
var completed_missions: PackedStringArray = PackedStringArray()

func load_catalog(json_path: String = "res://data/missions/act1_harare_missions.json") -> int:
	if not FileAccess.file_exists(json_path):
		return 0
	var raw := FileAccess.get_file_as_string(json_path)
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) == TYPE_DICTIONARY and parsed.has("missions"):
		missions_catalog = parsed["missions"]
		return missions_catalog.size()
	return 0

func start_mission(mission_id: String) -> bool:
	for m in missions_catalog:
		if str(m.get("id", "")) == mission_id:
			active_mission = m
			active_stage_index = 0
			mission_started.emit(mission_id, str(m.get("title", "")))
			_emit_current_stage()
			return true
	return false

func complete_current_stage() -> void:
	if active_mission.is_empty():
		return
	var stages: Array = active_mission.get("stages", [])
	active_stage_index += 1
	if active_stage_index >= stages.size():
		var mid := str(active_mission.get("id", ""))
		if not completed_missions.has(mid):
			completed_missions.append(mid)
		active_mission = {}
		active_stage_index = -1
		mission_completed.emit(mid)
	else:
		_emit_current_stage()

func _emit_current_stage() -> void:
	var stages: Array = active_mission.get("stages", [])
	if active_stage_index < 0 or active_stage_index >= stages.size():
		return
	var st: Dictionary = stages[active_stage_index]
	var wp := HarareGeo.to_world(float(st.get("lat", -17.8292)), float(st.get("lon", 31.0522)))
	stage_advanced.emit(str(active_mission.get("id", "")), active_stage_index, str(st.get("objective", "")), wp)
