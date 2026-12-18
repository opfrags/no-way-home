# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Zone:    LOC-10 (ZoneRoot_MountPleasant — Mount Pleasant Megachurch Complex)
# File:    res://scripts/world/mount_pleasant_loc10/mount_pleasant_zone_controller.gd
# Role:    Master district controller for ZoneRoot_MountPleasant. Loads precincts
#          manifest, strips legacy placeholders, wires ZESA blackout & 94 dB choir
#          acoustic masking, and exposes M08/M28/S03_01-03 mission sockets.
# ==============================================================================
class_name MountPleasantZoneController
extends Node3D

signal zesa_blackout_changed(is_blackout: bool)
signal choir_masking_changed(active: bool, spl_db: float)

const MOUNT_PLEASANT_BOUNDS: AABB = AABB(Vector3(-1250.0, -30.0, -5400.0), Vector3(1600.0, 200.0, 1600.0))
const DEFAULT_PRECINCTS_MANIFEST: String = "res://data/zones/loc10_mount_pleasant_precincts.json"

@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var zesa_bridge_path: NodePath = NodePath("ZesaMountPleasantGrid")
@export var ambience_rig_path: NodePath = NodePath("MountPleasantAmbienceCrowdRig")
@export var filler_stripper_path: NodePath = NodePath("FillerStripper")
@export var mission_registry_path: NodePath = NodePath("MissionSocketRegistry")
@export var manifest_path: String = DEFAULT_PRECINCTS_MANIFEST
@export var strip_fillers_on_ready: bool = true

var manifest_data: Dictionary = {}
var _is_blackout: bool = false


func _ready() -> void:
	if not is_in_group(&"loc10_zone_root"):
		add_to_group(&"loc10_zone_root")
	if not is_in_group(&"zesa_listener"):
		add_to_group(&"zesa_listener")
	if not is_in_group(&"zesa_power_consumer"):
		add_to_group(&"zesa_power_consumer")
	load_manifest()
	_wire_subsystems()
	if strip_fillers_on_ready:
		var stripper: Node = get_node_or_null(filler_stripper_path)
		if stripper != null and stripper.has_method("strip_legacy_fillers"):
			stripper.call("strip_legacy_fillers")


func load_manifest() -> Dictionary:
	manifest_data = {}
	if manifest_path.is_empty() or not FileAccess.file_exists(manifest_path):
		return manifest_data
	var raw_text: String = FileAccess.get_file_as_string(manifest_path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		manifest_data = parsed as Dictionary
	return manifest_data


func set_zesa_blackout(is_blackout: bool) -> void:
	if _is_blackout == is_blackout:
		return
	_is_blackout = is_blackout
	zesa_blackout_changed.emit(_is_blackout)
	var bridge: Node = get_zesa_bridge()
	if bridge != null and bridge.has_method("on_zesa_blackout"):
		bridge.call("on_zesa_blackout", _is_blackout)
	var ambience: Node = get_node_or_null(ambience_rig_path)
	if ambience != null and ambience.has_method("set_zesa_blackout"):
		ambience.call("set_zesa_blackout", _is_blackout)


func on_zesa_blackout(is_blackout: bool) -> void:
	set_zesa_blackout(is_blackout)


func set_district_power(district_id: String, powered: bool) -> void:
	if district_id.is_empty() or district_id == "mount_pleasant_megachurch" or district_id == "all":
		set_zesa_blackout(not powered)


func is_zesa_blackout() -> bool:
	return _is_blackout


func get_zesa_bridge() -> Node3D:
	var direct: Node = get_node_or_null(zesa_bridge_path)
	if direct is Node3D:
		return direct as Node3D
	var tree: SceneTree = get_tree()
	if tree != null:
		return tree.get_first_node_in_group(&"loc10_zesa_bridge") as Node3D
	return null


func get_choir_acoustic_controller() -> Node3D:
	var tree: SceneTree = get_tree()
	if tree != null:
		return tree.get_first_node_in_group(&"loc10_choir_acoustic_mask") as Node3D
	return null


func get_av_vault_controller() -> Node3D:
	var tree: SceneTree = get_tree()
	if tree != null:
		return tree.get_first_node_in_group(&"loc10_av_vault_controller") as Node3D
	return null


func get_satellite_uplink_controller() -> Node3D:
	var tree: SceneTree = get_tree()
	if tree != null:
		return tree.get_first_node_in_group(&"loc10_satellite_uplink") as Node3D
	return null


func get_mission_registry() -> Node:
	return get_node_or_null(mission_registry_path)


func find_mission_socket_marker(mission_id: String) -> Marker3D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	for node: Node in tree.get_nodes_in_group(&"loc10_mission_socket"):
		if node is Marker3D and str(node.get_meta(&"mission_id", "")) == mission_id:
			return node as Marker3D
	return null


func get_precinct_nodes() -> Array[Node3D]:
	var result: Array[Node3D] = []
	var container: Node = get_node_or_null(precinct_sockets_path)
	if container == null:
		return result
	for child: Node in container.get_children():
		if child is Node3D:
			result.append(child as Node3D)
	return result


func _wire_subsystems() -> void:
	var choir: Node3D = get_choir_acoustic_controller()
	if choir != null and choir.has_signal("masking_window_changed") and not choir.is_connected("masking_window_changed", Callable(self, "_on_choir_masking_changed")):
		choir.connect("masking_window_changed", Callable(self, "_on_choir_masking_changed"))
	var bridge: Node3D = get_zesa_bridge()
	if bridge != null and bridge.has_signal("megachurch_power_changed") and not bridge.is_connected("megachurch_power_changed", Callable(self, "_on_bridge_power_changed")):
		bridge.connect("megachurch_power_changed", Callable(self, "_on_bridge_power_changed"))


func _on_choir_masking_changed(active: bool, spl_db: float) -> void:
	choir_masking_changed.emit(active, spl_db)


func _on_bridge_power_changed(powered: bool, _source: String, _blind_spot: bool) -> void:
	var next_blackout: bool = not powered
	if _is_blackout != next_blackout:
		_is_blackout = next_blackout
		zesa_blackout_changed.emit(_is_blackout)
	var ambience: Node = get_node_or_null(ambience_rig_path)
	if ambience != null and ambience.has_method("set_zesa_blackout"):
		ambience.call("set_zesa_blackout", next_blackout)
