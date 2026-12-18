# LOC-14: ZoneRoot_ChiveroLeisure Master District Controller
# Mounts Lake Chivero floating bullion lodge & jetty (VEH-07 Boat anchor), Borrowdale/Donnybrook Burnouts spinning pit,
# and Old Hararians Sports Club (Milton Park) & Ama2K Fest concert stage; wires ZESA hooks & M16/S07_02/S07_04 sockets.
extends Node3D
class_name ChiveroLeisureZoneController

signal zesa_state_changed(powered: bool)

const PRECINCT_SCENE_PATHS: Dictionary = {
	&"lake_chivero_lodge": "res://scenes/world/zones/chivero_leisure_loc14/lake_chivero_lodge_precinct.tscn",
	&"donnybrook_burnouts": "res://scenes/world/zones/chivero_leisure_loc14/donnybrook_burnouts_precinct.tscn",
	&"old_hararians_stage": "res://scenes/world/zones/chivero_leisure_loc14/old_hararians_stage_precinct.tscn",
}
const DEFAULT_MANIFEST_PATH: String = "res://data/zones/loc14_chivero_leisure_manifest.json"

@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var filler_stripper_path: NodePath = NodePath("FillerStripper")
@export var mission_sockets_path: NodePath = NodePath("MissionSockets")
@export var manifest_path: String = DEFAULT_MANIFEST_PATH
@export var strip_fillers_on_ready: bool = true
@export var initial_zesa_powered: bool = true

var zesa_powered: bool = true
var manifest_data: Dictionary = {}


func _ready() -> void:
	add_to_group(&"loc14_zone_root")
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
		for light in tree.get_nodes_in_group(&"chivero_leisure_zesa_lights"):
			if light is Light3D:
				(light as Light3D).visible = powered
		for ctrl in tree.get_nodes_in_group(&"loc14_event_controller"):
			if ctrl.has_method("set_zesa_state"):
				ctrl.call("set_zesa_state", powered)
	zesa_state_changed.emit(powered)


func set_district_power(district_id: String, powered: bool) -> void:
	if district_id.is_empty() or district_id == "chivero_leisure" or district_id == "all":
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
	for node in tree.get_nodes_in_group(&"loc14_mission_socket"):
		if node is Marker3D and str(node.get_meta(&"mission_id", "")) == mission_id:
			return node as Marker3D
	return null


func get_lake_chivero_boat_anchor() -> Marker3D:
	var tree := get_tree()
	if tree == null:
		return null
	for node in tree.get_nodes_in_group(&"veh07_lake_chivero_boat_anchor"):
		if node is Marker3D:
			return node as Marker3D
	return null


func get_event_controllers() -> Array[Node3D]:
	var result: Array[Node3D] = []
	var tree := get_tree()
	if tree == null:
		return result
	for node in tree.get_nodes_in_group(&"loc14_event_controller"):
		if node is Node3D:
			result.append(child_as_node3d(node))
	return result


func child_as_node3d(node: Node) -> Node3D:
	return node as Node3D


func get_event_controller_by_mode(mode_name: String) -> Node3D:
	for ctrl in get_event_controllers():
		if str(ctrl.get("venue_mode")) == mode_name:
			return ctrl
	return null
