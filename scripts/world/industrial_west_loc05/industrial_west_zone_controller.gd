# LOC-05: ZoneRoot_IndustrialWest Master District Controller
# Mounts Southerton/Workington yards (Lytton Rd), Workington ZESA Substation, and NRZ Rail Sidings,
# strips legacy fillers, wires ZESA blackout hooks, and exposes M09/M12/M13/M24/S05_02 mission sockets.
extends Node3D
class_name IndustrialWestZoneController

signal zesa_state_changed(powered: bool)
signal rail_siding_routed(switch_id: String, state_name: String)

const PRECINCT_SCENE_PATHS: Dictionary = {
	&"workington_zesa_substation": "res://scenes/world/zones/industrial_west_loc05/workington_zesa_substation_precinct.tscn",
	&"southerton_lytton_yards": "res://scenes/world/zones/industrial_west_loc05/southerton_lytton_yards_precinct.tscn",
	&"nrz_rail_sidings": "res://scenes/world/zones/industrial_west_loc05/nrz_rail_sidings_corridor.tscn",
}
const DEFAULT_MANIFEST_PATH: String = "res://data/zones/loc05_industrial_west_manifest.json"

@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var filler_stripper_path: NodePath = NodePath("FillerStripper")
@export var mission_sockets_path: NodePath = NodePath("MissionSockets")
@export var manifest_path: String = DEFAULT_MANIFEST_PATH
@export var strip_fillers_on_ready: bool = true
@export var initial_zesa_powered: bool = true

var zesa_powered: bool = true
var manifest_data: Dictionary = {}


func _ready() -> void:
	add_to_group(&"loc05_zone_root")
	add_to_group(&"zesa_grid_listener")
	add_to_group(&"zesa_power_consumer")
	load_manifest()
	zesa_powered = initial_zesa_powered
	if strip_fillers_on_ready:
		var stripper := get_node_or_null(filler_stripper_path)
		if stripper and stripper.has_method("strip_legacy_fillers"):
			stripper.strip_legacy_fillers()
	_bind_rail_switches()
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
		for light in tree.get_nodes_in_group(&"industrial_west_zesa_lights"):
			if light is Light3D:
				(light as Light3D).visible = powered
	zesa_state_changed.emit(powered)


func set_district_power(district_id: String, powered: bool) -> void:
	if district_id.is_empty() or district_id == "industrial_west" or district_id == "all":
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
	for node in tree.get_nodes_in_group(&"loc05_mission_socket"):
		if node is Marker3D and str(node.get_meta(&"mission_id", "")) == mission_id:
			return node as Marker3D
	return null


func get_substation_switchgear() -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null
	for node in tree.get_nodes_in_group(&"loc05_substation_switchgear"):
		if node is Node3D:
			return node as Node3D
	return null


func get_rail_siding_switch() -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null
	for node in tree.get_nodes_in_group(&"loc05_rail_switches"):
		if node is Node3D:
			return node as Node3D
	return null


func _bind_rail_switches() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for sw in tree.get_nodes_in_group(&"loc05_rail_switches"):
		if sw.has_signal("siding_switch_state_changed"):
			var cb := Callable(self, "_on_rail_switch_changed").bind(sw)
			if not sw.is_connected("siding_switch_state_changed", cb):
				sw.connect("siding_switch_state_changed", cb)


func _on_rail_switch_changed(_new_state: int, _prev_state: int, _actor_id: String, sw: Node) -> void:
	var sw_id: String = str(sw.get("switch_id"))
	var state_name: String = str(sw.call("get_state_name")) if sw.has_method("get_state_name") else ""
	rail_siding_routed.emit(sw_id, state_name)
