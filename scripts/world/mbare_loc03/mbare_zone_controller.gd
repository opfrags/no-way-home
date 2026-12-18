# LOC-03: ZoneRoot_Mbare Master District Controller
# Mounts Mbare precinct sub-scenes, strips legacy fillers, wires ZESA blackout hooks, NavMesh crowd-blend & mission sockets.
extends Node3D
class_name MbareZoneController

signal zesa_state_changed(powered: bool)

const PRECINCT_SCENE_PATHS: Dictionary = {
	&"mbare_musika": "res://scenes/world/zones/mbare_loc03/mbare_musika_precinct.tscn",
	&"magaba_siyaso": "res://scenes/world/zones/mbare_loc03/magaba_siyaso_yards.tscn",
	&"matapi_flats": "res://scenes/world/zones/mbare_loc03/matapi_flats_precinct.tscn",
	&"stodart_hall": "res://scenes/world/zones/mbare_loc03/stodart_hall_precinct.tscn",
	&"mbare_flyover": "res://scenes/world/zones/mbare_loc03/mbare_flyover_corridor.tscn",
}

@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var filler_stripper_path: NodePath = NodePath("FillerStripper")
@export var ambience_rig_path: NodePath = NodePath("AmbienceCrowdRig")
@export var crowd_nav_path: NodePath = NodePath("CrowdBlendNavMesh")
@export var mission_registry_path: NodePath = NodePath("MissionSocketRegistry")
@export var strip_fillers_on_ready: bool = true
@export var initial_zesa_powered: bool = true

var zesa_powered: bool = true


func _ready() -> void:
	add_to_group(&"loc03_zone_root")
	add_to_group(&"zesa_grid_listener")
	zesa_powered = initial_zesa_powered
	if strip_fillers_on_ready:
		var stripper := get_node_or_null(filler_stripper_path)
		if stripper and stripper.has_method("strip_legacy_fillers"):
			stripper.strip_legacy_fillers()
	on_zesa_grid_state_changed(zesa_powered)


func on_zesa_grid_state_changed(powered: bool) -> void:
	zesa_powered = powered
	var rig := get_node_or_null(ambience_rig_path)
	if rig and rig.has_method("set_zesa_state"):
		rig.set_zesa_state(powered)
	var tree := get_tree()
	if tree != null:
		for light in tree.get_nodes_in_group(&"mbare_zesa_lights"):
			if light is Light3D:
				(light as Light3D).visible = powered
		for genset in tree.get_nodes_in_group(&"mbare_zesa_genset"):
			if genset.has_method("on_zesa_grid_state_changed"):
				genset.on_zesa_grid_state_changed(powered)
	zesa_state_changed.emit(powered)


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
	for node in tree.get_nodes_in_group(&"loc03_mission_socket"):
		if node is Marker3D and str(node.get_meta(&"mission_id", "")) == mission_id:
			return node as Marker3D
	return null
