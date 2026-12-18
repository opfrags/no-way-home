# LOC-13: ZoneRoot_OuterGranite Master District Controller
# Mounts Harare Kopje Overlook, Epworth Balancing Rocks & Domboshava Domes, Mabvuku Quarry,
# and Mazowe Rd ZINARA Tollgate; strips legacy fillers, wires ZESA blackout hooks,
# controls tollgate boom barriers, and exposes M04/M18/M19/M20/S01_02-04 mission sockets.
extends Node3D
class_name OuterGraniteZoneController

signal zesa_state_changed(powered: bool)

const PRECINCT_SCENE_PATHS: Dictionary = {
	&"harare_kopje_overlook": "res://scenes/world/zones/outer_granite_loc13/harare_kopje_overlook_precinct.tscn",
	&"epworth_domboshava_granite": "res://scenes/world/zones/outer_granite_loc13/epworth_domboshava_granite_precinct.tscn",
	&"mabvuku_quarry": "res://scenes/world/zones/outer_granite_loc13/mabvuku_quarry_precinct.tscn",
	&"mazowe_tollgate": "res://scenes/world/zones/outer_granite_loc13/mazowe_tollgate_precinct.tscn",
}
const DEFAULT_MANIFEST_PATH: String = "res://data/zones/loc13_outer_granite_manifest.json"

@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var filler_stripper_path: NodePath = NodePath("FillerStripper")
@export var mission_sockets_path: NodePath = NodePath("MissionSockets")
@export var manifest_path: String = DEFAULT_MANIFEST_PATH
@export var strip_fillers_on_ready: bool = true
@export var initial_zesa_powered: bool = true

var zesa_powered: bool = true
var manifest_data: Dictionary = {}


func _ready() -> void:
	add_to_group(&"loc13_zone_root")
	add_to_group(&"zesa_grid_listener")
	add_to_group(&"zesa_power_consumer")
	load_manifest()
	zesa_powered = initial_zesa_powered
	if strip_fillers_on_ready:
		var stripper := get_node_or_null(filler_stripper_path)
		if stripper and stripper.has_method("strip_legacy_fillers"):
			stripper.strip_legacy_fillers()
	on_zesa_grid_state_changed(zesa_powered)


func load_manifest() -> Dictionary:
	manifest_data = {}
	if manifest_path.is_empty() or not FileAccess.file_exists(manifest_path):
		return manifest_data
	var raw: String = FileAccess.get_file_as_string(manifest_path)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		manifest_data = parsed as Dictionary
	return manifest_data


func on_zesa_grid_state_changed(powered: bool) -> void:
	zesa_powered = powered
	var tree := get_tree()
	if tree != null:
		for light in tree.get_nodes_in_group(&"outer_granite_zesa_lights"):
			if light is Light3D:
				(light as Light3D).visible = powered
		for ctrl in tree.get_nodes_in_group(&"loc13_tollgate_controller"):
			if ctrl.has_method("set_zesa_state"):
				ctrl.call("set_zesa_state", powered)
	zesa_state_changed.emit(powered)


func set_district_power(district_id: String, powered: bool) -> void:
	if district_id.is_empty() or district_id == "outer_granite" or district_id == "all":
		on_zesa_grid_state_changed(powered)


func get_precinct_nodes() -> Array[Node3D]:
	var result: Array[Node3D] = []
	var root := get_node_or_null(precinct_sockets_path)
	if root == null:
		return result
	for child in root.get_children():
		if child is Node3D:
			result.append(child as Node3D)
	return result


func find_mission_socket_marker(mission_id: String) -> Marker3D:
	var tree := get_tree()
	if tree == null:
		return null
	for node in tree.get_nodes_in_group(&"loc13_mission_socket"):
		if node is Marker3D and str(node.get_meta(&"mission_id", "")) == mission_id:
			return node as Marker3D
	return null


func get_tollgate_boom_controller() -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null
	for node in tree.get_nodes_in_group(&"loc13_tollgate_controller"):
		if node is Node3D:
			return node as Node3D
	return null
