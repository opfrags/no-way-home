# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Task:    LOC-09 | Borrowdale Mission Socket Registry (M06, M17, M23, M32, E02)
# Parent:  ZoneRoot_Borrowdale | 100% Harare, Zimbabwe | 4-Tier Shadow Heat
# ==============================================================================
class_name BorrowdaleMissionSocketRegistry
extends Node

const DEFAULT_DATA_PATH: String = "res://data/zones/loc09_borrowdale_mission_sockets.json"
const MAX_SHADOW_HEAT_TIER: int = 4

signal registry_loaded(socket_count: int)


class MissionSocket extends RefCounted:
	var socket_id: String = ""
	var mission_id: String = ""
	var landmark: String = ""
	var role: String = ""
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
		push_error("LOC-09: Missing socket registry JSON at %s" % path)
		return false

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("LOC-09: Failed to open %s (err=%d)" % [path, FileAccess.get_open_error()])
		return false
	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_error("LOC-09: Invalid root JSON object in %s" % path)
		return false

	var root_dict: Dictionary = parsed as Dictionary
	var raw_missions: Variant = root_dict.get("missions", {})
	if not (raw_missions is Dictionary):
		push_error("LOC-09: Missing 'missions' dictionary in %s" % path)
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


func get_socket_count() -> int:
	return _sockets_by_id.size()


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
		var sock: MissionSocket = get_socket(str(id_val))
		if sock != null:
			result.append(sock)
	return result


func get_sockets_by_bench_tag(tag: String) -> Array[MissionSocket]:
	var result: Array[MissionSocket] = []
	var raw_ids: Variant = _tag_socket_ids.get(tag, [])
	if not (raw_ids is Array):
		return result
	for id_val: Variant in (raw_ids as Array):
		var sock: MissionSocket = get_socket(str(id_val))
		if sock != null:
			result.append(sock)
	return result


func get_supported_missions() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for key: Variant in _mission_socket_ids.keys():
		out.append(str(key))
	return out


func _clear_cache() -> void:
	_sockets_by_id.clear()
	_mission_socket_ids.clear()
	_tag_socket_ids.clear()
	_is_loaded = false


func _parse_socket(mission_id: String, entry: Dictionary) -> MissionSocket:
	var sock_id: String = str(entry.get("socket_id", ""))
	if sock_id.is_empty():
		return null
	var sock: MissionSocket = MissionSocket.new()
	sock.socket_id = sock_id
	sock.mission_id = mission_id
	sock.landmark = str(entry.get("landmark", ""))
	sock.role = str(entry.get("role", ""))
	var pos_raw: Variant = entry.get("world_pos", [0.0, 0.0, 0.0])
	if pos_raw is Array and (pos_raw as Array).size() >= 3:
		var arr: Array = pos_raw as Array
		sock.world_position = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	sock.facing_yaw_deg = float(entry.get("facing_yaw_deg", 0.0))
	sock.shadow_heat_tier = clampi(int(entry.get("shadow_heat_tier", 0)), 0, MAX_SHADOW_HEAT_TIER)
	var tags_raw: Variant = entry.get("bench_vision_tags", [])
	var tags: PackedStringArray = PackedStringArray()
	if tags_raw is Array:
		for t: Variant in (tags_raw as Array):
			tags.append(str(t))
	sock.bench_vision_tags = tags
	return sock


func _register_socket(sock: MissionSocket) -> void:
	_sockets_by_id[sock.socket_id] = sock
	if not _mission_socket_ids.has(sock.mission_id):
		_mission_socket_ids[sock.mission_id] = []
	var mlist: Array = _mission_socket_ids[sock.mission_id] as Array
	mlist.append(sock.socket_id)
	for tag: String in sock.bench_vision_tags:
		if not _tag_socket_ids.has(tag):
			_tag_socket_ids[tag] = []
		var tlist: Array = _tag_socket_ids[tag] as Array
		tlist.append(sock.socket_id)
