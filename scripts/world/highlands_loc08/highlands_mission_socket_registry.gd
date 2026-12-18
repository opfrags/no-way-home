# ==============================================================================
# No Way Home — LOC-08: Highlands 5-Mission Socket Registry
# ------------------------------------------------------------------------------
# Missions Supported: M06, M12, M13, M21, S07_01 (NITE-01)
# Geo: HarareGeo (1u = 1m, +X East, -Z North, +Y Up) | 4-Tier Shadow Heat Only
# ==============================================================================
class_name HighlandsMissionSocketRegistry
extends Node

const DEFAULT_DATA_PATH: String = "res://data/zones/loc08_highlands_mission_sockets.json"
const MAX_SHADOW_HEAT_TIER: int = 4

signal registry_loaded(socket_count: int)


class MissionSocket extends RefCounted:
	var socket_id: String = ""
	var mission_id: String = ""
	var landmark: String = ""
	var role: String = ""
	var local_position: Vector3 = Vector3.ZERO
	var world_position: Vector3 = Vector3.ZERO
	var facing_yaw_deg: float = 0.0
	var shadow_heat_tier: int = 0
	var bench_vision_tags: PackedStringArray = PackedStringArray()

	func has_bench_tag(tag: String) -> bool:
		return bench_vision_tags.has(tag)


@export_file("*.json") var data_path: String = DEFAULT_DATA_PATH

var _sockets_by_id: Dictionary = {}
var _mission_socket_ids: Dictionary = {}
var _tag_socket_ids: Dictionary = {}
var _is_loaded: bool = false


func _ready() -> void:
	load_registry(data_path)


func is_registry_loaded() -> bool:
	return _is_loaded


func load_registry(path: String = DEFAULT_DATA_PATH) -> bool:
	_clear_cache()
	if not FileAccess.file_exists(path):
		push_error("LOC-08: Missing socket registry JSON at %s" % path)
		return false

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("LOC-08: Failed to open %s (err=%d)" % [path, FileAccess.get_open_error()])
		return false

	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_error("LOC-08: Invalid root JSON object in %s" % path)
		return false

	var root_dict: Dictionary = parsed as Dictionary
	var raw_missions: Variant = root_dict.get("missions", {})
	if not (raw_missions is Dictionary):
		push_error("LOC-08: Missing 'missions' dictionary in %s" % path)
		return false

	var missions_dict: Dictionary = raw_missions as Dictionary
	for mission_key: Variant in missions_dict.keys():
		var mission_id: String = str(mission_key)
		var raw_list: Variant = missions_dict.get(mission_key, [])
		if not (raw_list is Array):
			continue
		for raw_entry: Variant in (raw_list as Array):
			if not (raw_entry is Dictionary):
				continue
			var socket: MissionSocket = _parse_socket(mission_id, raw_entry as Dictionary)
			if socket != null:
				_register_socket(socket)

	_is_loaded = _sockets_by_id.size() > 0
	registry_loaded.emit(_sockets_by_id.size())
	return _is_loaded


func get_socket(socket_id: String) -> MissionSocket:
	var found: Variant = _sockets_by_id.get(socket_id, null)
	if found is MissionSocket:
		return found as MissionSocket
	return null


func get_sockets_for_mission(mission_id: String) -> Array[MissionSocket]:
	var result: Array[MissionSocket] = []
	var raw_ids: Variant = _mission_socket_ids.get(mission_id, [])
	if not (raw_ids is Array):
		return result
	for id_val: Variant in (raw_ids as Array):
		var socket: MissionSocket = get_socket(str(id_val))
		if socket != null:
			result.append(socket)
	return result


func get_sockets_by_bench_tag(tag: String) -> Array[MissionSocket]:
	var result: Array[MissionSocket] = []
	var raw_ids: Variant = _tag_socket_ids.get(tag, [])
	if not (raw_ids is Array):
		return result
	for id_val: Variant in (raw_ids as Array):
		var socket: MissionSocket = get_socket(str(id_val))
		if socket != null:
			result.append(socket)
	return result


func get_registered_missions() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for k: Variant in _mission_socket_ids.keys():
		out.append(str(k))
	return out


func _clear_cache() -> void:
	_sockets_by_id.clear()
	_mission_socket_ids.clear()
	_tag_socket_ids.clear()
	_is_loaded = false


func _parse_socket(mission_id: String, entry: Dictionary) -> MissionSocket:
	var socket_id: String = str(entry.get("socket_id", ""))
	if socket_id.is_empty():
		return null
	var heat_tier: int = _to_int(entry.get("shadow_heat_tier", 0), 0)
	if heat_tier < 0 or heat_tier > MAX_SHADOW_HEAT_TIER:
		push_error("LOC-08: Socket %s invalid Shadow Heat tier %d" % [socket_id, heat_tier])
		return null
	var socket: MissionSocket = MissionSocket.new()
	socket.socket_id = socket_id
	socket.mission_id = mission_id
	socket.landmark = str(entry.get("landmark", ""))
	socket.role = str(entry.get("role", ""))
	socket.local_position = _parse_vec3(entry.get("local_pos", []))
	socket.world_position = _parse_vec3(entry.get("world_pos", []))
	socket.facing_yaw_deg = _to_float(entry.get("facing_yaw_deg", 0.0), 0.0)
	socket.shadow_heat_tier = heat_tier
	socket.bench_vision_tags = _parse_tags(entry.get("bench_vision_tags", []))
	return socket


func _register_socket(socket: MissionSocket) -> void:
	_sockets_by_id[socket.socket_id] = socket
	if not _mission_socket_ids.has(socket.mission_id):
		var new_list: Array[String] = []
		_mission_socket_ids[socket.mission_id] = new_list
	(_mission_socket_ids[socket.mission_id] as Array).append(socket.socket_id)
	for tag: String in socket.bench_vision_tags:
		if not _tag_socket_ids.has(tag):
			var new_t: Array[String] = []
			_tag_socket_ids[tag] = new_t
		(_tag_socket_ids[tag] as Array).append(socket.socket_id)


func _parse_vec3(raw: Variant) -> Vector3:
	if not (raw is Array):
		return Vector3.ZERO
	var arr: Array = raw as Array
	if arr.size() < 3:
		return Vector3.ZERO
	return Vector3(_to_float(arr[0], 0.0), _to_float(arr[1], 0.0), _to_float(arr[2], 0.0))


func _parse_tags(raw: Variant) -> PackedStringArray:
	var tags: PackedStringArray = PackedStringArray()
	if not (raw is Array):
		return tags
	for item: Variant in (raw as Array):
		var s: String = str(item)
		if not s.is_empty():
			tags.append(s)
	return tags


func _to_float(val: Variant, fallback: float) -> float:
	if val is float:
		return val as float
	if val is int:
		return float(val as int)
	return fallback


func _to_int(val: Variant, fallback: int) -> int:
	if val is int:
		return val as int
	if val is float:
		return int(val as float)
	return fallback
