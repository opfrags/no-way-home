# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Strict-Typed, Zero Warnings)
# Task:    LOC-04 (ZoneRoot_IndustrialEast — Graniteside & Msasa District)
# File:    res://scripts/world/industrial_east_loc04/industrial_east_zone_controller.gd
# Purpose: Master district controller for ZoneRoot_IndustrialEast. Streams
#          precinct sub-scenes (Bheki's Foundry, Msasa Fuel Depot) with LOD
#          tiers (220m / 520m / 1050m), propagates SYS-02 ZESA blackout &
#          12s/90s blind-spot states, and resolves LOC-04 mission sockets.
# ==============================================================================
class_name IndustrialEastZoneController
extends Node3D

signal precinct_mounted(socket_name: String, instance: Node3D)
signal precinct_unmounted(socket_name: String)
signal precinct_lod_changed(socket_name: String, lod_tier: int)
signal zesa_blackout_changed(is_blackout: bool, blind_spot_active: bool)
signal shadow_heat_tier_changed(tier: int)
signal mission_socket_activated(mission_id: String, socket_id: String, world_pos: Vector3)

const DISTRICT_ID: String = "industrial_east_loc04"
const INDUSTRIAL_EAST_BOUNDS: AABB = AABB(Vector3(850.0, -30.0, 350.0), Vector3(6700.0, 220.0, 3400.0))
const LOD_NEAR_M: float = 220.0
const LOD_MID_M: float = 520.0
const LOD_FAR_M: float = 1050.0
const STREAM_HYSTERESIS_M: float = 120.0
const ZESA_ATS_BLIND_SPOT_SEC: float = 12.0
const ZESA_CONTAMINATED_BLACKOUT_SEC: float = 90.0
const MAX_SHADOW_HEAT_TIER: int = 4

const SUPPORTED_MISSIONS: PackedStringArray = PackedStringArray([
	"M03", "M04", "M10", "M12", "M24", "M29",
	"S05_01", "S05_02", "S05_03", "S05_04",
])

@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var graniteside_yards_path: NodePath = NodePath("GranitesideIndustrialYards")
@export var zesa_root_path: NodePath = NodePath("ZesaIndustrialRoot")
@export var ambience_root_path: NodePath = NodePath("AmbienceAudioRoot")
@export var mission_sockets_root_path: NodePath = NodePath("MissionSockets")
@export var mission_sockets_json_path: String = "res://data/zones/loc04_industrial_east_mission_sockets.json"
@export var poll_interval_sec: float = 0.25
@export var auto_stream_precincts: bool = true
@export var initial_zesa_blackout: bool = false
@export var precinct_scene_paths: Dictionary = {
	"Socket_BhekisFoundry": "res://scenes/world/zones/industrial_east_loc04/bhekis_foundry_interior.tscn",
	"Socket_MsasaFuelDepot": "res://scenes/world/zones/industrial_east_loc04/msasa_fuel_depot.tscn",
}

var _sockets: Dictionary = {}
var _mounted: Dictionary = {}
var _pending_loads: Dictionary = {}
var _lod_tiers: Dictionary = {}
var _mission_socket_markers: Dictionary = {}
var _mission_socket_catalog: Dictionary = {}

var _is_blackout: bool = false
var _blind_spot_remaining_sec: float = 0.0
var _diesel_contaminated: bool = false
var _shadow_heat_tier: int = 0
var _accum_sec: float = 0.0


func _ready() -> void:
	if not is_in_group(&"loc04_zone_root"):
		add_to_group(&"loc04_zone_root")
	if not is_in_group(&"zesa_listener"):
		add_to_group(&"zesa_listener")
	if not is_in_group(&"zesa_power_consumer"):
		add_to_group(&"zesa_power_consumer")
	_index_precinct_sockets()
	_index_mission_markers()
	_load_mission_socket_catalog()
	_bind_zesa_grid()
	if initial_zesa_blackout:
		set_zesa_blackout(true)


func _process(delta: float) -> void:
	if _blind_spot_remaining_sec > 0.0:
		_blind_spot_remaining_sec = maxf(0.0, _blind_spot_remaining_sec - delta)
		if _blind_spot_remaining_sec == 0.0:
			zesa_blackout_changed.emit(_is_blackout, false)

	if not _pending_loads.is_empty():
		_poll_threaded_loads()

	if not auto_stream_precincts:
		return

	_accum_sec += delta
	if _accum_sec < poll_interval_sec:
		return
	_accum_sec = 0.0
	_evaluate_streaming_and_lod()


func set_zesa_blackout(is_blackout: bool) -> void:
	if _is_blackout == is_blackout:
		return
	_is_blackout = is_blackout
	if _is_blackout:
		_blind_spot_remaining_sec = ZESA_CONTAMINATED_BLACKOUT_SEC if _diesel_contaminated else ZESA_ATS_BLIND_SPOT_SEC
	else:
		_blind_spot_remaining_sec = 0.0

	zesa_blackout_changed.emit(_is_blackout, is_electronic_security_blind())

	var zesa_root: Node = get_node_or_null(zesa_root_path)
	if zesa_root != null:
		_propagate_zesa(zesa_root, _is_blackout, true)

	var yards_root: Node = get_node_or_null(graniteside_yards_path)
	if yards_root != null:
		_propagate_zesa(yards_root, _is_blackout, true)

	var ambience_root: Node = get_node_or_null(ambience_root_path)
	if ambience_root != null:
		_propagate_zesa(ambience_root, _is_blackout, false)

	for key: Variant in _mounted.keys():
		var inst: Node = _mounted.get(key) as Node
		if is_instance_valid(inst):
			_propagate_zesa(inst, _is_blackout, false)


func on_zesa_blackout(is_blackout: bool) -> void:
	set_zesa_blackout(is_blackout)


func on_zesa_grid_state_changed(powered: bool) -> void:
	set_zesa_blackout(not powered)


func set_district_power(district_id: String, powered: bool) -> void:
	if district_id.is_empty() or district_id == DISTRICT_ID or district_id == "LOC-04":
		set_zesa_blackout(not powered)


func set_diesel_contaminated(contaminated: bool) -> void:
	_diesel_contaminated = contaminated


func is_zesa_blackout() -> bool:
	return _is_blackout


func is_electronic_security_blind() -> bool:
	return _is_blackout and _blind_spot_remaining_sec > 0.0


func get_blind_spot_remaining_sec() -> float:
	return _blind_spot_remaining_sec


func set_shadow_heat_tier(tier: int) -> void:
	var clamped: int = clampi(tier, 0, MAX_SHADOW_HEAT_TIER)
	if _shadow_heat_tier == clamped:
		return
	_shadow_heat_tier = clamped
	shadow_heat_tier_changed.emit(_shadow_heat_tier)


func get_shadow_heat_tier() -> int:
	return _shadow_heat_tier


func is_point_in_district(world_pos: Vector3) -> bool:
	return INDUSTRIAL_EAST_BOUNDS.has_point(world_pos)


func mount_precinct_immediate(socket_name: String) -> Node3D:
	if _mounted.has(socket_name):
		return _mounted.get(socket_name) as Node3D
	var scene_path: String = str(precinct_scene_paths.get(socket_name, ""))
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return null
	var res: Resource = ResourceLoader.load(scene_path, "PackedScene")
	if res is PackedScene:
		_mount_precinct(socket_name, res as PackedScene)
		return _mounted.get(socket_name) as Node3D
	return null


func unmount_precinct(socket_name: String) -> void:
	_unload_precinct(socket_name)


func get_mounted_precinct(socket_name: String) -> Node3D:
	return _mounted.get(socket_name) as Node3D


func get_mission_sockets(mission_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var raw_list: Variant = _mission_socket_catalog.get(mission_id, [])
	if raw_list is Array:
		var arr: Array = raw_list as Array
		for entry: Variant in arr:
			if entry is Dictionary:
				result.append(entry as Dictionary)
	return result


func activate_mission_socket(mission_id: String, socket_id: String) -> bool:
	if not SUPPORTED_MISSIONS.has(mission_id):
		return false
	var marker: Marker3D = _mission_socket_markers.get(socket_id) as Marker3D
	if marker != null:
		mission_socket_activated.emit(mission_id, socket_id, marker.global_position)
		return true
	var entries: Array[Dictionary] = get_mission_sockets(mission_id)
	for entry: Dictionary in entries:
		if str(entry.get("socket_id", "")) == socket_id:
			var pos_val: Variant = entry.get("world_pos", [0.0, 0.0, 0.0])
			var world_pos: Vector3 = Vector3.ZERO
			if pos_val is Array and (pos_val as Array).size() >= 3:
				var coords: Array = pos_val as Array
				world_pos = Vector3(float(coords[0]), float(coords[1]), float(coords[2]))
			mission_socket_activated.emit(mission_id, socket_id, world_pos)
			return true
	return false


func _index_precinct_sockets() -> void:
	_sockets.clear()
	var container: Node = get_node_or_null(precinct_sockets_path)
	if container == null:
		return
	for child: Node in container.get_children():
		if child is Marker3D:
			var marker: Marker3D = child as Marker3D
			_sockets[String(marker.name)] = marker


func _index_mission_markers() -> void:
	_mission_socket_markers.clear()
	var container: Node = get_node_or_null(mission_sockets_root_path)
	if container == null:
		return
	for child: Node in container.get_children():
		if child is Marker3D:
			var marker: Marker3D = child as Marker3D
			_mission_socket_markers[String(marker.name)] = marker


func _load_mission_socket_catalog() -> void:
	_mission_socket_catalog.clear()
	if mission_sockets_json_path.is_empty() or not FileAccess.file_exists(mission_sockets_json_path):
		return
	var file: FileAccess = FileAccess.open(mission_sockets_json_path, FileAccess.READ)
	if file == null:
		return
	var raw_text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		var root_dict: Dictionary = parsed as Dictionary
		var missions_val: Variant = root_dict.get("missions", {})
		if missions_val is Dictionary:
			_mission_socket_catalog = missions_val as Dictionary


func _bind_zesa_grid() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var grid: Node = tree.get_first_node_in_group(&"zesa_grid")
	if grid == null:
		return
	if grid.has_signal(&"blackout_changed") and not grid.is_connected(&"blackout_changed", Callable(self, &"set_zesa_blackout")):
		var err: Error = grid.connect(&"blackout_changed", Callable(self, &"set_zesa_blackout"))
		if err != OK:
			push_warning("IndustrialEastZoneController: Failed to bind zesa_grid blackout_changed signal.")
	if grid.has_method(&"is_blackout"):
		var current: Variant = grid.call(&"is_blackout")
		if current is bool:
			set_zesa_blackout(current as bool)


func _evaluate_streaming_and_lod() -> void:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var cam: Camera3D = viewport.get_camera_3d()
	if cam == null:
		return
	var cam_pos: Vector3 = cam.global_position
	for key: Variant in _sockets.keys():
		var socket_name: String = str(key)
		var marker: Marker3D = _sockets.get(socket_name) as Marker3D
		if marker == null:
			continue
		var dist: float = cam_pos.distance_to(marker.global_position)
		if dist <= LOD_FAR_M:
			_ensure_streamed(socket_name)
			var tier: int = _compute_lod_tier(dist)
			if _mounted.has(socket_name) and int(_lod_tiers.get(socket_name, -1)) != tier:
				_lod_tiers[socket_name] = tier
				var mounted_node: Node3D = _mounted.get(socket_name) as Node3D
				if is_instance_valid(mounted_node):
					_apply_lod_tier(mounted_node, tier)
					precinct_lod_changed.emit(socket_name, tier)
		elif dist > LOD_FAR_M + STREAM_HYSTERESIS_M:
			_unload_precinct(socket_name)


func _compute_lod_tier(dist: float) -> int:
	if dist <= LOD_NEAR_M:
		return 0
	if dist <= LOD_MID_M:
		return 1
	return 2


func _ensure_streamed(socket_name: String) -> void:
	if _mounted.has(socket_name) or _pending_loads.has(socket_name):
		return
	var scene_path: String = str(precinct_scene_paths.get(socket_name, ""))
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return
	var err: Error = ResourceLoader.load_threaded_request(scene_path, "PackedScene")
	if err == OK:
		_pending_loads[socket_name] = scene_path


func _poll_threaded_loads() -> void:
	var completed: Array[String] = []
	for key: Variant in _pending_loads.keys():
		var socket_name: String = str(key)
		var scene_path: String = str(_pending_loads.get(socket_name, ""))
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(scene_path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			completed.append(socket_name)
			var res: Resource = ResourceLoader.load_threaded_get(scene_path)
			if res is PackedScene:
				_mount_precinct(socket_name, res as PackedScene)
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			completed.append(socket_name)
	for socket_name: String in completed:
		_pending_loads.erase(socket_name)


func _mount_precinct(socket_name: String, packed: PackedScene) -> void:
	var marker: Marker3D = _sockets.get(socket_name) as Marker3D
	if marker == null or _mounted.has(socket_name):
		return
	var raw_inst: Node = packed.instantiate()
	if not (raw_inst is Node3D):
		raw_inst.queue_free()
		return
	var inst: Node3D = raw_inst as Node3D
	inst.add_to_group(&"loc04_mounted")
	marker.add_child(inst)
	_mounted[socket_name] = inst

	var tier: int = 0
	var viewport: Viewport = get_viewport()
	if viewport != null:
		var cam: Camera3D = viewport.get_camera_3d()
		if cam != null:
			tier = _compute_lod_tier(cam.global_position.distance_to(marker.global_position))
	_lod_tiers[socket_name] = tier
	_apply_lod_tier(inst, tier)
	_propagate_zesa(inst, _is_blackout, false)
	precinct_mounted.emit(socket_name, inst)


func _unload_precinct(socket_name: String) -> void:
	_pending_loads.erase(socket_name)
	if not _mounted.has(socket_name):
		return
	var inst: Node3D = _mounted.get(socket_name) as Node3D
	_mounted.erase(socket_name)
	_lod_tiers.erase(socket_name)
	if is_instance_valid(inst):
		inst.queue_free()
	precinct_unmounted.emit(socket_name)


func _apply_lod_tier(root: Node3D, tier: int) -> void:
	if root.has_method(&"set_lod_tier"):
		root.call(&"set_lod_tier", tier)
	var max_dist: float = LOD_FAR_M if tier == 2 else (LOD_MID_M if tier == 1 else LOD_NEAR_M)
	_apply_lod_recursive(root, tier, max_dist)


func _apply_lod_recursive(node: Node, tier: int, max_dist: float) -> void:
	var n_name: String = String(node.name)
	if node is Node3D and (n_name == "LOD0" or n_name == "LOD1" or n_name == "LOD2"):
		var n3d: Node3D = node as Node3D
		n3d.visible = (n_name == "LOD%d" % tier)
		return
	if node is GeometryInstance3D:
		var geo: GeometryInstance3D = node as GeometryInstance3D
		if geo.visibility_range_end <= 0.0:
			geo.visibility_range_end = max_dist
	for child: Node in node.get_children():
		_apply_lod_recursive(child, tier, max_dist)


func _propagate_zesa(node: Node, is_blackout: bool, toggle_lights: bool) -> void:
	if node.has_method(&"on_zesa_blackout"):
		node.call(&"on_zesa_blackout", is_blackout)
	elif node.has_method(&"set_zesa_blackout"):
		node.call(&"set_zesa_blackout", is_blackout)
	if toggle_lights and node is Light3D and not node.is_in_group(&"zesa_backup_power"):
		var light: Light3D = node as Light3D
		light.visible = not is_blackout
	for child: Node in node.get_children():
		_propagate_zesa(child, is_blackout, toggle_lights)
