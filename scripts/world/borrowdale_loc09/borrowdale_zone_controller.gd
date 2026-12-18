# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Task:    LOC-09 | ZoneRoot_Borrowdale Master District Controller
# Setting: Borrowdale Village (Sam Levy's) & Borrowdale Brooke Golf Estate, Harare
# Missions: M06, M17, M23, M32, E02
# ==============================================================================
class_name BorrowdaleZoneController
extends Node3D

signal zesa_blackout_changed(is_blackout: bool)
signal precinct_lod_changed(precinct_name: String, lod_tier: int)

const BORROWDALE_BOUNDS: AABB = AABB(Vector3(-120.0, -25.0, -260.0), Vector3(380.0, 120.0, 340.0))
const LOD_NEAR_M: float = 220.0
const LOD_MID_M: float = 520.0
const LOD_FAR_M: float = 1050.0
const DEFAULT_PRECINCTS_PATH: String = "res://data/zones/loc09_borrowdale_precincts.json"

@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var zesa_root_path: NodePath = NodePath("ZesaBorrowdaleRoot")
@export var ambience_root_path: NodePath = NodePath("AmbienceCrowdRoot")
@export var filler_stripper_path: NodePath = NodePath("FillerStripper")
@export var mission_registry_path: NodePath = NodePath("MissionSocketRegistry")
@export var precincts_manifest_path: String = DEFAULT_PRECINCTS_PATH
@export var strip_fillers_on_ready: bool = true
@export var poll_interval_sec: float = 0.25

var zesa_powered: bool = true
var precincts_manifest: Dictionary = {}

var _is_blackout: bool = false
var _accum_sec: float = 0.0
var _lod_tiers: Dictionary = {}


func _ready() -> void:
	if not is_in_group(&"loc09_zone_root"):
		add_to_group(&"loc09_zone_root")
	if not is_in_group(&"zesa_listener"):
		add_to_group(&"zesa_listener")
	if not is_in_group(&"zesa_power_consumer"):
		add_to_group(&"zesa_power_consumer")
	load_precincts_manifest()
	if strip_fillers_on_ready:
		var stripper: Node = get_node_or_null(filler_stripper_path)
		if stripper != null and stripper.has_method("strip_legacy_fillers"):
			stripper.call("strip_legacy_fillers")
	_bind_zesa_grid()


func _process(delta: float) -> void:
	_accum_sec += delta
	if _accum_sec < poll_interval_sec:
		return
	_accum_sec = 0.0
	_evaluate_lod()


func load_precincts_manifest() -> Dictionary:
	precincts_manifest = {}
	if precincts_manifest_path.is_empty() or not FileAccess.file_exists(precincts_manifest_path):
		return precincts_manifest
	var raw: String = FileAccess.get_file_as_string(precincts_manifest_path)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		precincts_manifest = parsed as Dictionary
	return precincts_manifest


func set_zesa_blackout(is_blackout: bool) -> void:
	if _is_blackout == is_blackout:
		return
	_is_blackout = is_blackout
	zesa_powered = not is_blackout
	zesa_blackout_changed.emit(_is_blackout)

	var zesa_root: Node = get_node_or_null(zesa_root_path)
	if zesa_root != null:
		_propagate_zesa(zesa_root, _is_blackout)
	var ambience_root: Node = get_node_or_null(ambience_root_path)
	if ambience_root != null:
		_propagate_zesa(ambience_root, _is_blackout)
	var precincts: Node = get_node_or_null(precinct_sockets_path)
	if precincts != null:
		_propagate_zesa(precincts, _is_blackout)

	var tree: SceneTree = get_tree()
	if tree != null:
		for light_node: Node in tree.get_nodes_in_group(&"borrowdale_zesa_lights"):
			if light_node is Light3D:
				(light_node as Light3D).visible = not _is_blackout


func on_zesa_blackout(is_blackout: bool) -> void:
	set_zesa_blackout(is_blackout)


func set_district_power(district_id: String, powered: bool) -> void:
	if district_id.is_empty() or district_id == "all" or district_id.begins_with("borrowdale"):
		set_zesa_blackout(not powered)


func is_zesa_blackout() -> bool:
	return _is_blackout


func get_precinct_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var container: Node = get_node_or_null(precinct_sockets_path)
	if container == null:
		return out
	for child: Node in container.get_children():
		if child is Node3D:
			out.append(child as Node3D)
	return out


func get_wine_bar_controller() -> Node3D:
	var container: Node = get_node_or_null(precinct_sockets_path)
	if container == null:
		return null
	return container.get_node_or_null("BorrowdaleWineBar") as Node3D


func get_gatehouse_controller() -> Node3D:
	var container: Node = get_node_or_null(precinct_sockets_path)
	if container == null:
		return null
	return container.get_node_or_null("BorrowdaleBrookeGatehouse") as Node3D


func get_board_fortress_controller() -> Node3D:
	var container: Node = get_node_or_null(precinct_sockets_path)
	if container == null:
		return null
	return container.get_node_or_null("BoardFortressEstate") as Node3D


func get_zesa_bridge() -> Node3D:
	var zesa_root: Node = get_node_or_null(zesa_root_path)
	if zesa_root == null:
		return null
	return zesa_root.get_node_or_null("ZesaBorrowdaleGrid") as Node3D


func get_mission_registry() -> Node:
	return get_node_or_null(mission_registry_path)


func find_mission_socket_marker(mission_id: String) -> Marker3D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	for node: Node in tree.get_nodes_in_group(&"loc09_mission_socket"):
		if node is Marker3D and str(node.get_meta(&"mission_id", "")) == mission_id:
			return node as Marker3D
	return null


func _bind_zesa_grid() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var grid: Node = tree.get_first_node_in_group(&"zesa_grid")
	if grid == null:
		return
	if grid.has_signal("blackout_changed"):
		var cb: Callable = Callable(self, "set_zesa_blackout")
		if not grid.is_connected("blackout_changed", cb):
			grid.connect("blackout_changed", cb)


func _propagate_zesa(node: Node, is_blackout: bool) -> void:
	if node.has_method("on_zesa_blackout"):
		node.call("on_zesa_blackout", is_blackout)
	elif node.has_method("set_zesa_blackout"):
		node.call("set_zesa_blackout", is_blackout)
	for child: Node in node.get_children():
		_propagate_zesa(child, is_blackout)


func _evaluate_lod() -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var cam: Camera3D = vp.get_camera_3d()
	if cam == null:
		return
	var cam_pos: Vector3 = cam.global_position
	for precinct: Node3D in get_precinct_nodes():
		var dist: float = cam_pos.distance_to(precinct.global_position)
		var tier: int = 0 if dist <= LOD_NEAR_M else (1 if dist <= LOD_MID_M else 2)
		var pname: String = String(precinct.name)
		if int(_lod_tiers.get(pname, -1)) != tier:
			_lod_tiers[pname] = tier
			precinct.visible = dist <= LOD_FAR_M
			precinct_lod_changed.emit(pname, tier)
