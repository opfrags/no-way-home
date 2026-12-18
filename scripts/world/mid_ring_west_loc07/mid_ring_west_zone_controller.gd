# ==============================================================================
# LOC-07: ZoneRoot_MidRingWest Master Zone Controller
# Coordinates Avondale Shopping Centre, Mai Moyo's Garden Flat, Second St Ext
# Ex-Jap Dealerships, and Westgate & Belvedere precincts; wires Mission Socket
# Registry (M02, M17, M25, S04_01..03), ZESA Grid Bridge, Ambience Rig, and
# Filler Stripper.
# ==============================================================================
class_name MidRingWestZoneController
extends Node3D

signal zesa_blackout_changed(is_blackout: bool)
signal zone_ready(zone_id: String)

const ZONE_ID: String = "LOC-07"
const SUPPORTED_MISSIONS: Array[String] = ["M02", "M17", "M25", "S04_01", "S04_02", "S04_03"]

@export_file("*.json") var manifest_path: String = "res://data/zones/loc07_mid_ring_west_precincts.json"
@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var zesa_bridge_path: NodePath = NodePath("ZesaMidRingWestRoot/ZesaMidRingWestGrid")
@export var ambience_rig_path: NodePath = NodePath("AmbienceCrowdRoot/MidRingWestAmbienceCrowdRig")
@export var filler_stripper_path: NodePath = NodePath("FillerStripper")
@export var mission_registry_path: NodePath = NodePath("MissionSocketRegistry")

var manifest_data: Dictionary = {}
var zesa_powered: bool = true

var _zesa_bridge: Node3D = null
var _ambience_rig: Node3D = null
var _mission_registry: Node = null


func _ready() -> void:
	add_to_group(&"loc07_zone_root")
	add_to_group(&"zesa_listener")
	add_to_group(&"zesa_grid_listener")
	_load_manifest()
	_zesa_bridge = get_node_or_null(zesa_bridge_path) as Node3D
	_ambience_rig = get_node_or_null(ambience_rig_path) as Node3D
	_mission_registry = get_node_or_null(mission_registry_path)

	if _zesa_bridge != null and _zesa_bridge.has_signal("district_blackout_toggled"):
		if not _zesa_bridge.is_connected("district_blackout_toggled", Callable(self, "_on_bridge_blackout_toggled")):
			_zesa_bridge.connect("district_blackout_toggled", Callable(self, "_on_bridge_blackout_toggled"))

	zone_ready.emit(ZONE_ID)


func _load_manifest() -> void:
	manifest_data = {}
	if not FileAccess.file_exists(manifest_path):
		push_error("LOC-07: Missing precinct manifest at %s" % manifest_path)
		return
	var f: FileAccess = FileAccess.open(manifest_path, FileAccess.READ)
	if f == null:
		return
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		manifest_data = parsed as Dictionary


func set_zesa_blackout(is_blackout: bool) -> void:
	zesa_powered = not is_blackout
	if _zesa_bridge != null and _zesa_bridge.has_method("on_zesa_blackout"):
		_zesa_bridge.call("on_zesa_blackout", is_blackout)
	if _ambience_rig != null and _ambience_rig.has_method("on_zesa_blackout"):
		_ambience_rig.call("on_zesa_blackout", is_blackout)
	var moyo: Node3D = get_mai_moyo_controller()
	if moyo != null and moyo.has_method("set_zesa_blackout"):
		moyo.call("set_zesa_blackout", is_blackout)
	zesa_blackout_changed.emit(is_blackout)


func on_zesa_blackout(is_blackout: bool) -> void:
	set_zesa_blackout(is_blackout)


func get_zesa_bridge() -> Node3D:
	return _zesa_bridge


func get_ambience_rig() -> Node3D:
	return _ambience_rig


func get_mission_registry() -> Node:
	return _mission_registry


func get_mai_moyo_controller() -> Node3D:
	var root_p: Node = get_node_or_null(precinct_sockets_path)
	if root_p == null:
		return null
	return root_p.get_node_or_null("MaiMoyoGardenFlat") as Node3D


func find_mission_socket_marker(mission_id: String) -> Marker3D:
	var root_p: Node = get_node_or_null(precinct_sockets_path)
	if root_p == null:
		return null
	return _search_mission_marker(root_p, mission_id)


func get_vehicle_anchor_markers() -> Array[Marker3D]:
	var out: Array[Marker3D] = []
	var root_p: Node = get_node_or_null(precinct_sockets_path)
	if root_p == null:
		return out
	var dealer: Node = root_p.get_node_or_null("SecondStDealerships")
	if dealer == null:
		return out
	var anchors: Node = dealer.get_node_or_null("VehicleAnchors")
	if anchors == null:
		return out
	for child: Node in anchors.get_children():
		if child is Marker3D:
			out.append(child as Marker3D)
	return out


func _search_mission_marker(node: Node, mission_id: String) -> Marker3D:
	if node is Marker3D:
		var nm: String = String(node.name)
		if nm.begins_with("MissionSocket_" + mission_id) or nm == mission_id:
			return node as Marker3D
	for child: Node in node.get_children():
		var found: Marker3D = _search_mission_marker(child, mission_id)
		if found != null:
			return found
	return null


func _on_bridge_blackout_toggled(is_blackout: bool) -> void:
	zesa_powered = not is_blackout
	if _ambience_rig != null:
		_ambience_rig.on_zesa_blackout(is_blackout)
	zesa_blackout_changed.emit(is_blackout)
