# ==============================================================================
# No Way Home — LOC-08: Queen of Hearts Night Market & Footbridge NITE-01 Rig
# ------------------------------------------------------------------------------
# Supports S07_01 / NITE-01 ("Queen of Hearts & Highlands Park Night Market"):
#   - Aria VIP badge clone socket at the 1 Hurworth Rd Craft Bar
#   - Tendai PA relay tap socket on the Design Quarters pedestrian footbridge
#   - Overhead warm festoon fairy-light lighting rig with ZESA inverter fallback
#   - Solo & 2-player co-op market walk-in / walk-out occupancy tracking
# ==============================================================================
class_name QueenOfHeartsNightlifeController
extends Node3D

signal vip_badge_cloned(actor_id: String, badge_id: String)
signal pa_relay_tapped(actor_id: String, frequency_mhz: float)
signal nite01_objectives_completed()
signal occupant_entered(actor_id: String)
signal occupant_exited(actor_id: String)

const DEFAULT_PA_FREQ_MHZ: float = 462.725

@export var badge_clone_socket_path: NodePath = NodePath("InteractionSockets/AriaBadgeCloneSocket")
@export var pa_relay_local_socket_path: NodePath = NodePath("InteractionSockets/LocalPAMixerSocket")
@export var festoon_light_paths: Array[NodePath] = []
@export var bar_accent_light_path: NodePath = NodePath("Lighting/CraftBarLight")

var _footbridge_node: Node = null
var _festoon_lights: Array[OmniLight3D] = []
var _bar_light: OmniLight3D = null

var _badge_cloned: bool = false
var _cloned_badge_id: String = ""
var _pa_relay_tapped: bool = false
var _pa_frequency_mhz: float = DEFAULT_PA_FREQ_MHZ
var _zesa_blackout: bool = false
var _occupants: Array[String] = []


func _ready() -> void:
	add_to_group(&"pbr_landmark")
	add_to_group(&"loc08_mounted")
	add_to_group(&"zesa_listener")
	_cache_lights()
	_refresh_festoon_lights()


func bind_footbridge_node(node: Node) -> void:
	_footbridge_node = node


func get_footbridge_pa_relay_socket() -> Area3D:
	if _footbridge_node != null and is_instance_valid(_footbridge_node):
		var sock: Node = _footbridge_node.get_node_or_null("InteractionSockets/TendaiPARelaySocket")
		if sock is Area3D:
			return sock as Area3D
	return get_node_or_null(pa_relay_local_socket_path) as Area3D


func clone_vip_badge(actor_id: String = "aria", badge_id: String = "HLD_VIP_QOH_07") -> bool:
	if actor_id.is_empty():
		return false
	_badge_cloned = true
	_cloned_badge_id = badge_id
	vip_badge_cloned.emit(actor_id, badge_id)
	if _badge_cloned and _pa_relay_tapped:
		nite01_objectives_completed.emit()
	return true


func tap_pa_relay(actor_id: String = "tendai", frequency_mhz: float = DEFAULT_PA_FREQ_MHZ) -> bool:
	if actor_id.is_empty():
		return false
	_pa_relay_tapped = true
	_pa_frequency_mhz = frequency_mhz
	if _footbridge_node != null and is_instance_valid(_footbridge_node):
		var led: Node = _footbridge_node.get_node_or_null("Lighting/PARelayBeaconLight")
		if led is OmniLight3D:
			var l: OmniLight3D = led as OmniLight3D
			l.light_color = Color(0.18, 0.96, 0.44, 1.0)
			l.light_energy = 1.6
	pa_relay_tapped.emit(actor_id, frequency_mhz)
	if _badge_cloned and _pa_relay_tapped:
		nite01_objectives_completed.emit()
	return true


func is_vip_badge_cloned() -> bool:
	return _badge_cloned


func is_pa_relay_tapped() -> bool:
	return _pa_relay_tapped


func is_nite01_objectives_complete() -> bool:
	return _badge_cloned and _pa_relay_tapped


func get_nite01_status() -> Dictionary:
	return {
		"badge_cloned": _badge_cloned,
		"badge_id": _cloned_badge_id,
		"pa_relay_tapped": _pa_relay_tapped,
		"pa_frequency_mhz": _pa_frequency_mhz,
		"complete": is_nite01_objectives_complete(),
		"zesa_blackout": _zesa_blackout,
		"occupants": _occupants.duplicate(),
	}


func on_zesa_blackout(is_blackout: bool) -> void:
	_zesa_blackout = is_blackout
	_refresh_festoon_lights()


func register_occupant(actor_id: String) -> void:
	if not _occupants.has(actor_id):
		_occupants.append(actor_id)
		occupant_entered.emit(actor_id)


func unregister_occupant(actor_id: String) -> void:
	if _occupants.has(actor_id):
		_occupants.erase(actor_id)
		occupant_exited.emit(actor_id)


func get_occupant_count() -> int:
	return _occupants.size()


func _cache_lights() -> void:
	_festoon_lights.clear()
	for p: NodePath in festoon_light_paths:
		var lamp: OmniLight3D = get_node_or_null(p) as OmniLight3D
		if lamp != null:
			_festoon_lights.append(lamp)
	_bar_light = get_node_or_null(bar_accent_light_path) as OmniLight3D


func _refresh_festoon_lights() -> void:
	# Queen of Hearts runs festoon strings on a small market inverter during ZESA cuts (dimmer warm glow)
	var energy: float = 0.72 if _zesa_blackout else 1.55
	var col: Color = Color(1.0, 0.72, 0.34, 1.0) if _zesa_blackout else Color(1.0, 0.80, 0.44, 1.0)
	for lamp: OmniLight3D in _festoon_lights:
		lamp.visible = true
		lamp.light_energy = energy
		lamp.light_color = col
	if _bar_light != null:
		_bar_light.light_energy = 0.85 if _zesa_blackout else 1.75
