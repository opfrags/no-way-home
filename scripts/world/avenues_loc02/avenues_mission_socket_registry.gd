# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Agent:   LOC02-A09 | Task: LOC-02 (Avenues 6-Mission Socket Registry)
# Date:    2026-12-18
# Parent:  ZoneRoot_Avenues
# Geo:     HarareGeo (1u = 1m, +X East, -Z North, +Y Up, Z in [-1350, -180])
# Lock:    100% Harare, Zimbabwe | Zero Gun Shops | 4-Tier Shadow Heat Only
# ==============================================================================
class_name AvenuesMissionSocketRegistry
extends Node

const DEFAULT_DATA_PATH: String = "res://data/zones/loc02_avenues_mission_sockets.json"
const AVENUES_Z_NORTH_LIMIT: float = -1350.0
const AVENUES_Z_SOUTH_LIMIT: float = -180.0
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
		push_error("LOC02-A09: Missing socket registry JSON at %s" % path)
		return false

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("LOC02-A09: Failed to open %s (err=%d)" % [path, FileAccess.get_open_error()])
		return false

	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_error("LOC02-A09: Invalid root JSON object in %s" % path)
		return false

	var root: Dictionary = parsed
	var raw_missions: Variant = root.get("missions", {})
	if not (raw_missions is Dictionary):
		push_error("LOC02-A09: Missing 'missions' dictionary in %s" % path)
		return false

	var missions_dict: Dictionary = raw_missions
	for mission_key: Variant in missions_dict.keys():
		var mission_id: String = str(mission_key)
		var raw_list: Variant = missions_dict.get(mission_key, [])
		if not (raw_list is Array):
			continue
		var entry_list: Array = raw_list
		for raw_entry: Variant in entry_list:
			if not (raw_entry is Dictionary):
				continue
			var entry_dict: Dictionary = raw_entry
			var socket: MissionSocket = _parse_socket(mission_id, entry_dict)
			if socket != null:
				_register_socket(socket)

	_is_loaded = _sockets_by_id.size() > 0
	registry_loaded.emit(_sockets_by_id.size())
	return _is_loaded


func get_socket(socket_id: String) -> MissionSocket:
	var found: Variant = _sockets_by_id.get(socket_id, null)
	if found is MissionSocket:
		return found
	return null


func get_sockets_for_mission(mission_id: String) -> Array[MissionSocket]:
	var result: Array[MissionSocket] = []
	var raw_ids: Variant = _mission_socket_ids.get(mission_id, [])
	if not (raw_ids is Array):
		return result
	var ids: Array = raw_ids
	for id_val: Variant in ids:
		var socket: MissionSocket = get_socket(str(id_val))
		if socket != null:
			result.append(socket)
	return result


func get_sockets_by_bench_tag(tag: String) -> Array[MissionSocket]:
	var result: Array[MissionSocket] = []
	var raw_ids: Variant = _tag_socket_ids.get(tag, [])
	if not (raw_ids is Array):
		return result
	var ids: Array = raw_ids
	for id_val: Variant in ids:
		var socket: MissionSocket = get_socket(str(id_val))
		if socket != null:
			result.append(socket)
	return result


func get_sockets_by_bench_tags_all(tags: PackedStringArray) -> Array[MissionSocket]:
	var result: Array[MissionSocket] = []
	if tags.is_empty():
		return result
	var candidates: Array[MissionSocket] = get_sockets_by_bench_tag(tags[0])
	for socket: MissionSocket in candidates:
		var matches_all: bool = true
		for idx: int in range(1, tags.size()):
			if not socket.has_bench_tag(tags[idx]):
				matches_all = false
				break
		if matches_all:
			result.append(socket)
	return result


func has_bench_vision_tag(socket_id: String, tag: String) -> bool:
	var socket: MissionSocket = get_socket(socket_id)
	if socket == null:
		return false
	return socket.has_bench_tag(tag)


func get_all_bench_vision_tags() -> PackedStringArray:
	var tags: PackedStringArray = PackedStringArray()
	for key: Variant in _tag_socket_ids.keys():
		tags.append(str(key))
	return tags


func _clear_cache() -> void:
	_sockets_by_id.clear()
	_mission_socket_ids.clear()
	_tag_socket_ids.clear()
	_is_loaded = false


func _parse_socket(mission_id: String, entry: Dictionary) -> MissionSocket:
	var socket_id: String = str(entry.get("socket_id", ""))
	if socket_id.is_empty():
		push_error("LOC02-A09: Empty socket_id in mission %s" % mission_id)
		return null

	var pos: Vector3 = _parse_vec3(entry.get("world_pos", []))
	if pos.z < AVENUES_Z_NORTH_LIMIT or pos.z > AVENUES_Z_SOUTH_LIMIT:
		push_error("LOC02-A09: Socket %s Z=%.2f outside Avenues bounds" % [socket_id, pos.z])
		return null

	var heat_tier: int = _to_int(entry.get("shadow_heat_tier", 0), 0)
	if heat_tier < 0 or heat_tier > MAX_SHADOW_HEAT_TIER:
		push_error("LOC02-A09: Socket %s invalid Shadow Heat tier %d" % [socket_id, heat_tier])
		return null

	var socket: MissionSocket = MissionSocket.new()
	socket.socket_id = socket_id
	socket.mission_id = mission_id
	socket.landmark = str(entry.get("landmark", ""))
	socket.role = str(entry.get("role", ""))
	socket.world_position = pos
	socket.facing_yaw_deg = _to_float(entry.get("facing_yaw_deg", 0.0), 0.0)
	socket.shadow_heat_tier = heat_tier
	socket.bench_vision_tags = _parse_tags(entry.get("bench_vision_tags", []))
	return socket


func _register_socket(socket: MissionSocket) -> void:
	_sockets_by_id[socket.socket_id] = socket

	if not _mission_socket_ids.has(socket.mission_id):
		var new_m_list: Array[String] = []
		_mission_socket_ids[socket.mission_id] = new_m_list
	var m_list: Array = _mission_socket_ids[socket.mission_id]
	m_list.append(socket.socket_id)

	for tag: String in socket.bench_vision_tags:
		if not _tag_socket_ids.has(tag):
			var new_t_list: Array[String] = []
			_tag_socket_ids[tag] = new_t_list
		var t_list: Array = _tag_socket_ids[tag]
		t_list.append(socket.socket_id)


func _parse_vec3(raw: Variant) -> Vector3:
	if not (raw is Array):
		return Vector3.ZERO
	var arr: Array = raw
	if arr.size() < 3:
		return Vector3.ZERO
	return Vector3(
		_to_float(arr[0], 0.0),
		_to_float(arr[1], 0.0),
		_to_float(arr[2], 0.0)
	)


func _parse_tags(raw: Variant) -> PackedStringArray:
	var tags: PackedStringArray = PackedStringArray()
	if not (raw is Array):
		return tags
	var arr: Array = raw
	for item: Variant in arr:
		var tag_str: String = str(item)
		if not tag_str.is_empty():
			tags.append(tag_str)
	return tags


func _to_float(val: Variant, fallback: float) -> float:
	if val is float:
		return val
	if val is int:
		return float(val)
	return fallback


func _to_int(val: Variant, fallback: int) -> int:
	if val is int:
		return val
	if val is float:
		return int(val)
	return fallback
