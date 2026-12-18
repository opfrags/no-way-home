# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Zone:    LOC-10 (ZoneRoot_MountPleasant — Mount Pleasant Megachurch Complex)
# File:    res://scripts/world/mount_pleasant_loc10/satellite_uplink_controller.gd
# Role:    Ku/C-Band Satellite Broadcast Uplink & 350 kVA Diesel Genset Pad
#          controller supporting M28 (Public Burn broadcast hijack), S03_02
#          (90s diesel sabotage), and S03_03 (RF encoder signal override).
# ==============================================================================
class_name SatelliteUplinkController
extends Node3D

signal rf_signal_hijacked(actor_id: String, mission_id: String, transponder_mhz: float)
signal diesel_sabotage_applied(actor_id: String, contaminated: bool)
signal dish_alignment_updated(azimuth_deg: float, elevation_deg: float)

const DEFAULT_TRANSPONDER_MHZ: float = 14250.5

@export var uplink_tap_socket_path: NodePath = NodePath("")
@export var rf_encoder_socket_path: NodePath = NodePath("")
@export var diesel_sabotage_socket_path: NodePath = NodePath("")
@export var uplink_beacon_light_path: NodePath = NodePath("")

var azimuth_deg: float = -18.0
var elevation_deg: float = 38.0
var rf_hijack_active: bool = false
var diesel_sabotaged: bool = false
var zesa_blackout_active: bool = false

var _beacon_light: Light3D = null


func _ready() -> void:
	add_to_group(&"loc10_satellite_uplink")
	add_to_group(&"zesa_listener")
	_beacon_light = get_node_or_null(uplink_beacon_light_path) as Light3D
	_refresh_beacon()


func set_dish_alignment(new_azimuth_deg: float, new_elevation_deg: float) -> void:
	azimuth_deg = wrapf(new_azimuth_deg, -180.0, 180.0)
	elevation_deg = clampf(new_elevation_deg, 15.0, 85.0)
	dish_alignment_updated.emit(azimuth_deg, elevation_deg)


func engage_rf_broadcast_hijack(actor_id: String = "tendai", mission_id: String = "M28") -> bool:
	if zesa_blackout_active:
		return false
	rf_hijack_active = true
	_refresh_beacon()
	rf_signal_hijacked.emit(actor_id, mission_id, DEFAULT_TRANSPONDER_MHZ)
	return true


func sabotage_standby_diesel(actor_id: String = "tendai", contaminated: bool = true) -> bool:
	diesel_sabotaged = contaminated
	var tree: SceneTree = get_tree()
	if tree != null:
		for node: Node in tree.get_nodes_in_group(&"loc10_zesa_bridge"):
			if node.has_method("sabotage_genset_diesel"):
				node.call("sabotage_genset_diesel", contaminated)
	diesel_sabotage_applied.emit(actor_id, contaminated)
	return true


func set_zesa_blackout(is_blackout: bool) -> void:
	zesa_blackout_active = is_blackout
	_refresh_beacon()


func on_zesa_blackout(is_blackout: bool) -> void:
	set_zesa_blackout(is_blackout)


func get_uplink_snapshot() -> Dictionary:
	return {
		"azimuth_deg": azimuth_deg,
		"elevation_deg": elevation_deg,
		"transponder_mhz": DEFAULT_TRANSPONDER_MHZ,
		"rf_hijack_active": rf_hijack_active,
		"diesel_sabotaged": diesel_sabotaged,
		"zesa_blackout": zesa_blackout_active,
	}


func _refresh_beacon() -> void:
	if _beacon_light == null:
		return
	if zesa_blackout_active:
		_beacon_light.light_color = Color(0.95, 0.14, 0.12, 1.0)
		_beacon_light.light_energy = 0.6
	elif rf_hijack_active:
		_beacon_light.light_color = Color(0.18, 0.94, 1.0, 1.0)
		_beacon_light.light_energy = 2.4
	else:
		_beacon_light.light_color = Color(1.0, 0.65, 0.18, 1.0)
		_beacon_light.light_energy = 1.4
