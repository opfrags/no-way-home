# ==============================================================================
# No Way Home — LOC-08: ZoneRoot_Highlands District Controller
# ------------------------------------------------------------------------------
# Zone: ZoneRoot_Highlands (Harare, Zimbabwe) | Engine: Godot 4.3 Forward+
# Manages Highlands Fortified Solar Mansion, 60kVA Generator House & Vault,
# Queen of Hearts Night Market (1 Hurworth Rd), Design Quarters & Footbridge,
# ZESA 12s/90s blackout propagation, and mission socket resolution.
# ==============================================================================
class_name HighlandsZoneController
extends Node3D

const ZesaBridgeScript = preload("res://scripts/world/highlands_loc08/zesa_highlands_bridge.gd")
const GensetVaultScript = preload("res://scripts/world/highlands_loc08/highlands_genset_vault_controller.gd")
const NightlifeScript = preload("res://scripts/world/highlands_loc08/queen_of_hearts_nightlife_controller.gd")
const AmbienceRigScript = preload("res://scripts/world/highlands_loc08/highlands_ambience_audio_rig.gd")
const MissionRegistryScript = preload("res://scripts/world/highlands_loc08/highlands_mission_socket_registry.gd")

signal precinct_mounted(precinct_id: String, instance: Node3D)
signal zesa_blackout_changed(is_blackout: bool)
signal mission_socket_resolved(mission_id: String, marker: Marker3D)

const HIGHLANDS_LOCAL_BOUNDS: AABB = AABB(Vector3(-180.0, -20.0, -180.0), Vector3(360.0, 120.0, 360.0))
const HARARE_GEO_ANCHOR: Vector3 = Vector3(4005.81, 0.0, -3339.33)
const MANIFEST_JSON_PATH: String = "res://data/zones/loc08_highlands_precincts.json"
const LOD_NEAR_M: float = 220.0
const LOD_MID_M: float = 520.0
const LOD_FAR_M: float = 1050.0

@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var zesa_root_path: NodePath = NodePath("ZesaHighlandsRoot")
@export var ambience_root_path: NodePath = NodePath("AmbienceCrowdRoot")
@export var filler_stripper_path: NodePath = NodePath("FillerStripper")
@export var mission_registry_path: NodePath = NodePath("MissionSocketRegistry")
@export var mission_markers_root_path: NodePath = NodePath("MissionSockets")
@export var manifest_path: String = MANIFEST_JSON_PATH

var manifest_data: Dictionary = {}
var zesa_powered: bool = true
var _is_blackout: bool = false
var _mission_markers: Dictionary = {}


func _ready() -> void:
	if not is_in_group(&"loc08_zone_root"):
		add_to_group(&"loc08_zone_root")
	if not is_in_group(&"zesa_listener"):
		add_to_group(&"zesa_listener")
	_load_manifest()
	_index_mission_markers()
	_bind_internal_controllers()


func get_zesa_bridge() -> Node3D:
	var zroot: Node = get_node_or_null(zesa_root_path)
	if zroot == null:
		return null
	if zroot is ZesaBridgeScript:
		return zroot as Node3D
	for child: Node in zroot.get_children():
		if child is ZesaBridgeScript:
			return child as Node3D
	return null


func get_genset_vault_controller() -> Node3D:
	var proot: Node = get_node_or_null(precinct_sockets_path)
	if proot == null:
		return null
	var node: Node = proot.get_node_or_null("HighlandsGensetVault")
	if node is GensetVaultScript:
		return node as Node3D
	return null


func get_nightlife_controller() -> Node3D:
	var proot: Node = get_node_or_null(precinct_sockets_path)
	if proot == null:
		return null
	var node: Node = proot.get_node_or_null("QueenOfHeartsMarket")
	if node is NightlifeScript:
		return node as Node3D
	return null


func get_ambience_rig() -> Node3D:
	var aroot: Node = get_node_or_null(ambience_root_path)
	if aroot == null:
		return null
	if aroot is AmbienceRigScript:
		return aroot as Node3D
	for child: Node in aroot.get_children():
		if child is AmbienceRigScript:
			return child as Node3D
	return null


func get_mission_registry() -> Node:
	var node: Node = get_node_or_null(mission_registry_path)
	if node is MissionRegistryScript:
		return node
	return null


func find_mission_socket_marker(mission_id: String) -> Marker3D:
	if _mission_markers.is_empty():
		_index_mission_markers()
	var found: Variant = _mission_markers.get(mission_id, null)
	if found is Marker3D:
		var m: Marker3D = found as Marker3D
		mission_socket_resolved.emit(mission_id, m)
		return m
	return null


func set_zesa_blackout(is_blackout: bool) -> void:
	if _is_blackout == is_blackout:
		return
	_is_blackout = is_blackout
	zesa_powered = not is_blackout
	zesa_blackout_changed.emit(_is_blackout)
	var ambience: Node3D = get_ambience_rig()
	if ambience != null:
		ambience.call("on_zesa_blackout", _is_blackout)
	var gv: Node3D = get_genset_vault_controller()
	if gv != null:
		gv.call("on_zesa_blackout", _is_blackout)
	var qoh: Node3D = get_nightlife_controller()
	if qoh != null:
		qoh.call("on_zesa_blackout", _is_blackout)


func on_zesa_blackout(is_blackout: bool) -> void:
	set_zesa_blackout(is_blackout)


func is_zesa_blackout() -> bool:
	return _is_blackout


func _load_manifest() -> void:
	manifest_data.clear()
	if not FileAccess.file_exists(manifest_path):
		return
	var file: FileAccess = FileAccess.open(manifest_path, FileAccess.READ)
	if file == null:
		return
	var raw_text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		manifest_data = parsed as Dictionary


func _index_mission_markers() -> void:
	_mission_markers.clear()
	var mroot: Node = get_node_or_null(mission_markers_root_path)
	if mroot != null:
		for child: Node in mroot.get_children():
			if child is Marker3D:
				var marker: Marker3D = child as Marker3D
				var mid: String = str(marker.get_meta("mission_id", ""))
				if mid.is_empty():
					mid = _extract_mission_id_from_name(String(marker.name))
				if not mid.is_empty() and not _mission_markers.has(mid):
					_mission_markers[mid] = marker


func _extract_mission_id_from_name(node_name: String) -> String:
	for token: String in ["S07_01", "M06", "M12", "M13", "M21"]:
		if node_name.contains(token):
			return token
	return ""


func _bind_internal_controllers() -> void:
	var bridge: Node3D = get_zesa_bridge()
	var gv: Node3D = get_genset_vault_controller()
	var qoh: Node3D = get_nightlife_controller()
	var proot: Node = get_node_or_null(precinct_sockets_path)

	if bridge != null:
		if not bridge.is_connected("highlands_blackout_changed", Callable(self, "_on_bridge_blackout_changed")):
			bridge.connect("highlands_blackout_changed", Callable(self, "_on_bridge_blackout_changed"))
		if gv != null:
			gv.call("bind_zesa_bridge", bridge)
			if not bridge.is_connected("vault_emergency_strobe_changed", Callable(gv, "set_vault_emergency_strobe")):
				bridge.connect("vault_emergency_strobe_changed", Callable(gv, "set_vault_emergency_strobe"))
		if proot != null:
			var mansion: Node = proot.get_node_or_null("HighlandsSolarMansion")
			if mansion != null:
				bridge.call("register_mansion_node", mansion)
			var dq: Node = proot.get_node_or_null("DesignQuartersFootbridge")
			if qoh != null and dq != null:
				qoh.call("bind_footbridge_node", dq)

	if proot != null:
		for child: Node in proot.get_children():
			if child is Node3D:
				var n3d: Node3D = child as Node3D
				if not n3d.is_in_group(&"loc08_mounted"):
					n3d.add_to_group(&"loc08_mounted")
				precinct_mounted.emit(String(n3d.name), n3d)


func _on_bridge_blackout_changed(is_blackout: bool, _source: String, _remaining_s: float) -> void:
	set_zesa_blackout(is_blackout)
