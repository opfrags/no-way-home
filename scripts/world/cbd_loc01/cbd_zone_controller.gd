# ==============================================================================
# File: scripts/world/cbd_loc01/cbd_zone_controller.gd
# Project: No Way Home — Harare Open-World (Godot 4.3 Forward+)
# Task: LOC-01 | Sub-Agent: LOC01-A02 | Date: 2026-12-17
# Purpose: Master controller for ZoneRoot_CBD managing dynamic sub-precinct
#          mounting, distance-based LOD streaming, ZESA power-grid state
#          propagation, and mission socket lookup across all 9 CBD precincts.
# ==============================================================================
class_name CbdZoneController
extends Node3D

signal precinct_mounted(precinct_id: StringName, instance: Node3D)
signal precinct_unmounted(precinct_id: StringName)
signal precinct_lod_changed(precinct_id: StringName, lod_tier: int)
signal zesa_state_changed(is_powered: bool, load_shedding_stage: int)
signal all_precincts_ready(mounted_count: int)

enum LodTier {
	UNLOADED = 0,
	PROXY_FAR = 1,
	MID_DETAIL = 2,
	FULL_PBR = 3,
}

class PrecinctRecord extends RefCounted:
	var precinct_id: StringName = &""
	var display_name: String = ""
	var socket: Marker3D = null
	var scene_path: String = ""
	var strip_radius_m: float = 125.0
	var gps_lat: float = 0.0
	var gps_lon: float = 0.0
	var mission_tags: PackedStringArray = PackedStringArray()
	var mounted_instance: Node3D = null
	var current_lod: int = LodTier.UNLOADED

@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var zesa_grid_root_path: NodePath = NodePath("ZesaGridRoot")
@export var bench_vision_root_path: NodePath = NodePath("BenchVisionRoot")
@export var ambience_crowd_root_path: NodePath = NodePath("AmbienceCrowdRoot")
@export var filler_stripper_path: NodePath = NodePath("FillerStripper")
@export var streaming_target_path: NodePath = NodePath("")

@export var auto_mount_on_ready: bool = true
@export var strip_fillers_on_mount: bool = true
@export var lod_full_distance_m: float = 280.0
@export var lod_mid_distance_m: float = 650.0
@export var lod_unload_distance_m: float = 1250.0
@export var streaming_poll_interval_sec: float = 0.25
@export var initial_zesa_powered: bool = true
@export var initial_load_shedding_stage: int = 0

var _precinct_sockets_root: Node3D = null
var _zesa_grid_root: Node3D = null
var _bench_vision_root: Node3D = null
var _ambience_crowd_root: Node3D = null
var _filler_stripper: CbdFillerStripper = null
var _streaming_target: Node3D = null

var _precincts: Dictionary = {}
var _precinct_order: Array[StringName] = []
var _zesa_powered: bool = true
var _load_shedding_stage: int = 0
var _streaming_timer: float = 0.0


func _ready() -> void:
	_resolve_internal_nodes()
	_index_precinct_sockets()
	_zesa_powered = initial_zesa_powered
	_load_shedding_stage = maxi(initial_load_shedding_stage, 0)

	if auto_mount_on_ready:
		var mounted_count: int = mount_all_precincts()
		all_precincts_ready.emit(mounted_count)

	set_zesa_grid_state(_zesa_powered, _load_shedding_stage)


func _process(delta: float) -> void:
	_streaming_timer += delta
	if _streaming_timer < streaming_poll_interval_sec:
		return
	_streaming_timer = 0.0
	var viewer_pos: Vector3 = _resolve_viewer_position()
	update_lod_streaming(viewer_pos)


func _resolve_internal_nodes() -> void:
	var sockets_node: Node = get_node_or_null(precinct_sockets_path)
	if sockets_node is Node3D:
		_precinct_sockets_root = sockets_node as Node3D
	var zesa_node: Node = get_node_or_null(zesa_grid_root_path)
	if zesa_node is Node3D:
		_zesa_grid_root = zesa_node as Node3D
	var bench_node: Node = get_node_or_null(bench_vision_root_path)
	if bench_node is Node3D:
		_bench_vision_root = bench_node as Node3D
	var ambience_node: Node = get_node_or_null(ambience_crowd_root_path)
	if ambience_node is Node3D:
		_ambience_crowd_root = ambience_node as Node3D
	var stripper_node: Node = get_node_or_null(filler_stripper_path)
	if stripper_node is CbdFillerStripper:
		_filler_stripper = stripper_node as CbdFillerStripper
	if not streaming_target_path.is_empty():
		var target_node: Node = get_node_or_null(streaming_target_path)
		if target_node is Node3D:
			_streaming_target = target_node as Node3D


func _index_precinct_sockets() -> void:
	_precincts.clear()
	_precinct_order.clear()
	if _precinct_sockets_root == null:
		return
	for child: Node in _precinct_sockets_root.get_children():
		if not (child is Marker3D):
			continue
		var marker: Marker3D = child as Marker3D
		var record: PrecinctRecord = PrecinctRecord.new()
		record.socket = marker
		record.precinct_id = StringName(str(marker.get_meta(&"precinct_id", marker.name.to_snake_case())))
		record.display_name = str(marker.get_meta(&"display_name", String(marker.name)))
		record.scene_path = str(marker.get_meta(&"scene_path", ""))
		record.strip_radius_m = float(marker.get_meta(&"strip_radius_m", 125.0))
		record.gps_lat = float(marker.get_meta(&"gps_lat", 0.0))
		record.gps_lon = float(marker.get_meta(&"gps_lon", 0.0))
		var raw_tags: Variant = marker.get_meta(&"mission_tags", PackedStringArray())
		if raw_tags is PackedStringArray:
			record.mission_tags = raw_tags as PackedStringArray
		_precincts[record.precinct_id] = record
		_precinct_order.append(record.precinct_id)


func mount_all_precincts() -> int:
	var mounted_count: int = 0
	for precinct_id: StringName in _precinct_order:
		if mount_precinct(precinct_id) != null:
			mounted_count += 1
	return mounted_count


func mount_precinct(precinct_id: StringName, override_scene_path: String = "") -> Node3D:
	var record: PrecinctRecord = _get_record(precinct_id)
	if record == null or record.socket == null:
		return null
	if record.mounted_instance != null and is_instance_valid(record.mounted_instance):
		return record.mounted_instance
	var resolved_path: String = override_scene_path if not override_scene_path.is_empty() else record.scene_path
	if resolved_path.is_empty() or not ResourceLoader.exists(resolved_path):
		return null
	var loaded_res: Resource = ResourceLoader.load(resolved_path)
	if not (loaded_res is PackedScene):
		return null
	var raw_instance: Node = (loaded_res as PackedScene).instantiate()
	if not (raw_instance is Node3D):
		raw_instance.queue_free()
		return null
	var instance_3d: Node3D = raw_instance as Node3D
	instance_3d.add_to_group(&"pbr_landmark")
	instance_3d.add_to_group(&"loc01_mounted")
	record.socket.add_child(instance_3d)
	record.mounted_instance = instance_3d
	record.current_lod = LodTier.FULL_PBR
	if strip_fillers_on_mount and _filler_stripper != null:
		var _strip_report: Dictionary = _filler_stripper.strip_fillers_in_radius(record.socket.global_position, record.strip_radius_m)
	_propagate_zesa_to_subtree(instance_3d, _zesa_powered, _load_shedding_stage)
	precinct_mounted.emit(precinct_id, instance_3d)
	precinct_lod_changed.emit(precinct_id, record.current_lod)
	return instance_3d


func unmount_precinct(precinct_id: StringName) -> bool:
	var record: PrecinctRecord = _get_record(precinct_id)
	if record == null or record.mounted_instance == null or not is_instance_valid(record.mounted_instance):
		return false
	record.mounted_instance.queue_free()
	record.mounted_instance = null
	record.current_lod = LodTier.UNLOADED
	precinct_unmounted.emit(precinct_id)
	precinct_lod_changed.emit(precinct_id, LodTier.UNLOADED)
	return true


func update_lod_streaming(viewer_global_pos: Vector3) -> void:
	for precinct_id: StringName in _precinct_order:
		var record: PrecinctRecord = _get_record(precinct_id)
		if record == null or record.socket == null:
			continue
		var p: Vector3 = record.socket.global_position
		var dist_m: float = Vector2(viewer_global_pos.x - p.x, viewer_global_pos.z - p.z).length()
		var target_lod: int = _compute_lod_tier(dist_m)
		if target_lod == record.current_lod:
			continue
		if target_lod == LodTier.UNLOADED:
			var _ok: bool = unmount_precinct(precinct_id)
			continue
		if record.mounted_instance == null or not is_instance_valid(record.mounted_instance):
			if mount_precinct(precinct_id) == null:
				continue
		record.current_lod = target_lod
		record.mounted_instance.visible = true
		if record.mounted_instance.has_method(&"set_lod_tier"):
			record.mounted_instance.call(&"set_lod_tier", target_lod)
		precinct_lod_changed.emit(precinct_id, target_lod)


func set_zesa_grid_state(is_powered: bool, load_shedding_stage: int = 0) -> void:
	_zesa_powered = is_powered
	_load_shedding_stage = maxi(load_shedding_stage, 0)
	if _zesa_grid_root != null:
		_propagate_zesa_to_subtree(_zesa_grid_root, _zesa_powered, _load_shedding_stage)
	for precinct_id: StringName in _precinct_order:
		var record: PrecinctRecord = _get_record(precinct_id)
		if record != null and record.mounted_instance != null and is_instance_valid(record.mounted_instance):
			_propagate_zesa_to_subtree(record.mounted_instance, _zesa_powered, _load_shedding_stage)
	zesa_state_changed.emit(_zesa_powered, _load_shedding_stage)


func _get_record(precinct_id: StringName) -> PrecinctRecord:
	if not _precincts.has(precinct_id):
		return null
	return _precincts[precinct_id] as PrecinctRecord


func _compute_lod_tier(distance_m: float) -> int:
	if distance_m <= lod_full_distance_m:
		return LodTier.FULL_PBR
	if distance_m <= lod_mid_distance_m:
		return LodTier.MID_DETAIL
	if distance_m <= lod_unload_distance_m:
		return LodTier.PROXY_FAR
	return LodTier.UNLOADED


func _propagate_zesa_to_subtree(root_node: Node, is_powered: bool, load_shedding_stage: int) -> void:
	if root_node.has_method(&"set_zesa_state"):
		root_node.call(&"set_zesa_state", is_powered, load_shedding_stage)
	elif root_node is Light3D and root_node.is_in_group(&"zesa_grid_light"):
		(root_node as Light3D).visible = is_powered
	for child: Node in root_node.get_children():
		_propagate_zesa_to_subtree(child, is_powered, load_shedding_stage)


func _resolve_viewer_position() -> Vector3:
	if _streaming_target != null and is_instance_valid(_streaming_target):
		return _streaming_target.global_position
	var vp: Viewport = get_viewport()
	if vp != null and vp.get_camera_3d() != null:
		return vp.get_camera_3d().global_position
	return global_position
