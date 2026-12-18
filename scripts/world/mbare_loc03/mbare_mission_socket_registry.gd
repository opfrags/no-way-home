# LOC-03: Mbare Mission Socket Registry (M03, M18, M31, E05, S02_02, S02_03)
extends Node
class_name MbareMissionSocketRegistry

const EXPECTED_MISSION_IDS: Array[String] = [
	"M03", "M18", "M31", "E05", "S02_02", "S02_03"
]

@export var sockets_json_path: String = "res://data/zones/loc03_mbare_mission_sockets.json"

var mission_sockets: Dictionary = {}


func _ready() -> void:
	load_sockets()


func load_sockets() -> void:
	if not FileAccess.file_exists(sockets_json_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(sockets_json_path))
	if typeof(parsed) == TYPE_DICTIONARY:
		mission_sockets = parsed.get("missions", {})


func has_mission(mission_id: String) -> bool:
	return mission_sockets.has(mission_id)


func get_all_mission_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for k in mission_sockets.keys():
		ids.append(str(k))
	return ids


func get_mission_meta(mission_id: String) -> Dictionary:
	if not mission_sockets.has(mission_id):
		return {}
	return mission_sockets[mission_id]


func get_mission_position(mission_id: String) -> Vector3:
	if not mission_sockets.has(mission_id):
		return Vector3.ZERO
	var arr: Array = mission_sockets[mission_id].get("position", [0.0, 0.0, 0.0])
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
