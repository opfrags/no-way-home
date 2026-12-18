# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Zone:    LOC-10 (ZoneRoot_MountPleasant — Mount Pleasant Megachurch Complex)
# File:    res://scripts/world/mount_pleasant_loc10/mount_pleasant_mission_socket_registry.gd
# Role:    5-Mission Socket Registry (M08, M28, S03_01, S03_02, S03_03) with
#          HarareGeo coordinates, 4-Tier Shadow Heat tiers, and Bench Vision tags.
# ==============================================================================
class_name MountPleasantMissionSocketRegistry
extends Node

const DEFAULT_DATA_PATH: String = "res://data/zones/loc10_mount_pleasant_mission_sockets.json"
const MAX_SHADOW_HEAT_TIER: int = 4

signal registry_loaded(socket_count: int)


class MissionSocket extends RefCounted:
	var socket_id: String = ""
	var mission_id: String = ""
	var landmark: String = ""
	var role: String = ""
	var world_position: Vector3 = Vector3.ZERO
	var local_position: Vector3 = Vector3.ZERO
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


func get_socket_count() -> int:
	return _sockets_by_id.size()


func load_registry(path: String = DEFAULT_DATA_PATH) -> bool:
	_clear_cache()
	if not FileAccess.file_exists(path):
		push_error("LOC10: Missing mission socket registry JSON at %s" % path)
		return false

	var raw_text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_error("LOC10: Invalid JSON root object in %s" % path)
		return false

	var root_dict: Dictionary = parsed as Dictionary
	var raw_missions: Variant = root_dict.get("missions", {})
	if not (raw_missions is Dictionary):
		push_error("LOC10: Missing 'missions' object in %s" % path)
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


func get_mission_ids() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for key: Variant in _mission_socket_ids.keys():
		ids.append(str(key))
	return ids


func _clear_cache() -> void:
	_sockets_by_id.clear()
	_mission_socket_ids.clear()
	_tag_socket_ids.clear()
	_is_loaded = false


func _parse_socket(mission_id: String, entry: Dictionary) -> MissionSocket:
	var sid: String = str(entry.get("socket_id", ""))
	if sid.is_empty():
		return null
	var s := MissionSocket.new()
	s.socket_id = sid
	s.mission_id = mission_id
	s.landmark = str(entry.get("landmark", ""))
	s.role = str(entry.get("role", ""))
	s.world_position = _parse_vec3(entry.get("world_pos", [0.0, 0.0, 0.0]))
	s.local_position = _parse_vec3(entry.get("local_pos", [0.0, 0.0, 0.0]))
	s.facing_yaw_deg = float(entry.get("facing_yaw_deg", 0.0))
	s.shadow_heat_tier = clampi(int(entry.get("shadow_heat_tier", 0)), 0, MAX_SHADOW_HEAT_TIER)
	var raw_tags: Variant = entry.get("bench_vision_tags", [])
	if raw_tags is Array:
		var tags := PackedStringArray()
		for t: Variant in (raw_tags as Array):
			tags.append(str(t))
		s.bench_vision_tags = tags
	return s


func _parse_vec3(raw_val: Variant) -> Vector3:
	if raw_val is Array:
		var arr: Array = raw_val as Array
		if arr.size() >= 3:
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO


func _register_socket(socket: MissionSocket) -> void:
	_sockets_by_id[socket.socket_id] = socket
	if not _mission_socket_ids.has(socket.mission_id):
		_mission_socket_ids[socket.mission_id] = []
	var m_list: Array = _mission_socket_ids[socket.mission_id] as Array
	m_list.append(socket.socket_id)
	for tag: String in socket.bench_vision_tags:
		if not _tag_socket_ids.has(tag):
			_tag_socket_ids[tag] = []
		var t_list: Array = _tag_socket_ids[tag] as Array
		t_list.append(socket.socket_id)
