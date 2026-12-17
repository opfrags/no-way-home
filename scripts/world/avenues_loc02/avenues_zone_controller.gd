# No Way Home | LOC-02 (Harare Avenues PBR District) | Agent: LOC02-A02 | 2026-12-18
# File: res://scripts/world/avenues_loc02/avenues_zone_controller.gd
# Godot 4.3 Forward+ (warnings-as-errors) — Streams Avenues precincts, manages LOD
# tiers (220m / 520m / 1050m), and forwards ZESA blackout events to district children.
class_name AvenuesZoneController
extends Node3D

signal precinct_mounted(socket_name: String, instance: Node3D)
signal precinct_unmounted(socket_name: String)
signal zesa_blackout_changed(is_blackout: bool)

const AVENUES_BOUNDS: AABB = AABB(Vector3(-750.0, -25.0, -1350.0), Vector3(1400.0, 180.0, 1200.0))
const LOD_NEAR_M: float = 220.0
const LOD_MID_M: float = 520.0
const LOD_FAR_M: float = 1050.0
const STREAM_HYSTERESIS_M: float = 120.0
const COLLISION_LAYER_WORLD: int = 1
const COLLISION_LAYER_PLAYERS: int = 2
const COLLISION_LAYER_VEHICLES: int = 4

@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var zesa_root_path: NodePath = NodePath("ZesaAvenuesRoot")
@export var ambience_root_path: NodePath = NodePath("AmbienceCrowdRoot")
@export var filler_stripper_path: NodePath = NodePath("FillerStripper")
@export var poll_interval_sec: float = 0.25
@export var precinct_scene_paths: Dictionary = {
	"Socket_WalkupCluster_Chitepo": "res://scenes/world/zones/avenues_loc02/avenues_walkup_blocks.tscn",
	"Socket_WalkupCluster_Tongogara": "res://scenes/world/zones/avenues_loc02/avenues_walkup_blocks.tscn",
	"Socket_Flat3B_Safehouse": "res://scenes/world/zones/avenues_loc02/flat_3b_safehouse.tscn",
	"Socket_KingsCutz_Barbershop": "res://scenes/world/zones/avenues_loc02/kings_cutz_barbershop.tscn",
	"Socket_FireEscapeCorridor": "res://scenes/world/zones/avenues_loc02/avenues_fire_escapes_rooftops.tscn",
	"Socket_GreenwoodPark": "res://scenes/world/zones/avenues_loc02/avenues_corridors_greenwood.tscn",
	"Socket_BainesMedicalStrip": "res://scenes/world/zones/avenues_loc02/zesa_avenues_grid.tscn",
}

var _sockets: Dictionary = {}
var _mounted: Dictionary = {}
var _pending_loads: Dictionary = {}
var _lod_tiers: Dictionary = {}
var _is_blackout: bool = false
var _accum_sec: float = 0.0


func _ready() -> void:
	if not is_in_group("loc02_zone_root"):
		add_to_group("loc02_zone_root")
	if not is_in_group("zesa_listener"):
		add_to_group("zesa_listener")
	_index_sockets()
	_bind_zesa_grid()


func _process(delta: float) -> void:
	if not _pending_loads.is_empty():
		_poll_threaded_loads()
	_accum_sec += delta
	if _accum_sec < poll_interval_sec:
		return
	_accum_sec = 0.0
	_evaluate_streaming_and_lod()


func set_zesa_blackout(is_blackout: bool) -> void:
	if _is_blackout == is_blackout:
		return
	_is_blackout = is_blackout
	zesa_blackout_changed.emit(_is_blackout)
	var zesa_root: Node = get_node_or_null(zesa_root_path)
	if zesa_root != null:
		_propagate_zesa(zesa_root, _is_blackout, true)
	var ambience_root: Node = get_node_or_null(ambience_root_path)
	if ambience_root != null:
		_propagate_zesa(ambience_root, _is_blackout, false)
	for key: Variant in _mounted.keys():
		var inst: Node = _mounted.get(key) as Node
		if is_instance_valid(inst):
			_propagate_zesa(inst, _is_blackout, false)


func on_zesa_blackout(is_blackout: bool) -> void:
	set_zesa_blackout(is_blackout)


func is_zesa_blackout() -> bool:
	return _is_blackout


func _index_sockets() -> void:
	_sockets.clear()
	var container: Node = get_node_or_null(precinct_sockets_path)
	if container == null:
		return
	for child: Node in container.get_children():
		if child is Marker3D:
			var marker: Marker3D = child as Marker3D
			_sockets[String(marker.name)] = marker


func _bind_zesa_grid() -> void:
	var grid: Node = get_tree().get_first_node_in_group("zesa_grid")
	if grid == null:
		return
	if grid.has_signal("blackout_changed") and not grid.is_connected("blackout_changed", Callable(self, "set_zesa_blackout")):
		grid.connect("blackout_changed", Callable(self, "set_zesa_blackout"))
	if grid.has_method("is_blackout"):
		var current: Variant = grid.call("is_blackout")
		if current is bool:
			set_zesa_blackout(current as bool)


func _evaluate_streaming_and_lod() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var cam_pos: Vector3 = cam.global_position
	for key: Variant in _sockets.keys():
		var socket_name: String = str(key)
		var marker: Marker3D = _sockets[socket_name] as Marker3D
		if marker == null:
			continue
		var dist: float = cam_pos.distance_to(marker.global_position)
		if dist <= LOD_FAR_M:
			_ensure_streamed(socket_name)
			var tier: int = _compute_lod_tier(dist)
			if _mounted.has(socket_name) and int(_lod_tiers.get(socket_name, -1)) != tier:
				_lod_tiers[socket_name] = tier
				var mounted_node: Node3D = _mounted[socket_name] as Node3D
				if is_instance_valid(mounted_node):
					_apply_lod_tier(mounted_node, tier)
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
		var scene_path: String = str(_pending_loads[socket_name])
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
	inst.add_to_group("loc02_mounted")
	marker.add_child(inst)
	_mounted[socket_name] = inst
	var cam: Camera3D = get_viewport().get_camera_3d()
	var tier: int = 0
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
	var inst: Node3D = _mounted[socket_name] as Node3D
	_mounted.erase(socket_name)
	_lod_tiers.erase(socket_name)
	if is_instance_valid(inst):
		inst.queue_free()
	precinct_unmounted.emit(socket_name)


func _apply_lod_tier(root: Node3D, tier: int) -> void:
	if root.has_method("set_lod_tier"):
		root.call("set_lod_tier", tier)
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
	if node.has_method("on_zesa_blackout"):
		node.call("on_zesa_blackout", is_blackout)
	elif node.has_method("set_zesa_blackout"):
		node.call("set_zesa_blackout", is_blackout)
	if toggle_lights and node is Light3D and not node.is_in_group("zesa_backup_power"):
		var light: Light3D = node as Light3D
		light.visible = not is_blackout
	for child: Node in node.get_children():
		_propagate_zesa(child, is_blackout, toggle_lights)
