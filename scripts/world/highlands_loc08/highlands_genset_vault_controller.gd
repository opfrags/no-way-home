# ==============================================================================
# No Way Home — LOC-08: 60kVA Generator House & Subterranean Vault Controller
# ------------------------------------------------------------------------------
# Manages:
#   - Sabotagable diesel fuel valve (triggers exact 90.0s blackout on ZESA cut)
#   - Subterranean Vault security keypad (bypassable during ZESA blackout)
#   - White overhead LEDs -> pulsing Red Emergency Strobe transition on blackout
#   - Solo & 2-player co-op walk-in / walk-out occupancy tracking
# ==============================================================================
class_name HighlandsGensetVaultController
extends Node3D

const ZesaBridgeScript = preload("res://scripts/world/highlands_loc08/zesa_highlands_bridge.gd")

signal fuel_valve_sabotaged(actor_id: String, blackout_window_s: float)
signal vault_keypad_unlocked(actor_id: String, via_blackout_bypass: bool)
signal occupant_entered(actor_id: String, zone_part: String)
signal occupant_exited(actor_id: String, zone_part: String)

@export var fuel_valve_socket_path: NodePath = NodePath("InteractionSockets/FuelValveSabotageSocket")
@export var vault_keypad_socket_path: NodePath = NodePath("InteractionSockets/VaultKeypadSocket")
@export var bullion_rack_socket_path: NodePath = NodePath("InteractionSockets/VaultBullionSocket")
@export var vault_white_light_paths: Array[NodePath] = []
@export var vault_red_strobe_paths: Array[NodePath] = []
@export var genset_work_light_path: NodePath = NodePath("Lighting/GensetHouseLight")

var _zesa_bridge: Node = null
var _white_lights: Array[OmniLight3D] = []
var _red_strobes: Array[OmniLight3D] = []
var _genset_light: OmniLight3D = null

var _valve_sabotaged: bool = false
var _vault_unlocked: bool = false
var _red_strobe_active: bool = false
var _strobe_phase: float = 0.0
var _occupants: Dictionary = {}  # actor_id -> zone_part


func _ready() -> void:
	add_to_group(&"pbr_landmark")
	add_to_group(&"loc08_mounted")
	add_to_group(&"zesa_listener")
	_cache_lights()
	_apply_lighting_state()


func _process(delta: float) -> void:
	if not _red_strobe_active or delta <= 0.0:
		return
	_strobe_phase += delta * 7.5
	var pulse: float = 0.35 + 1.85 * pow(0.5 + 0.5 * sin(_strobe_phase), 2.0)
	for strobe: OmniLight3D in _red_strobes:
		strobe.visible = true
		strobe.light_energy = pulse


func bind_zesa_bridge(bridge: Node) -> void:
	_zesa_bridge = bridge
	if _zesa_bridge != null:
		set_vault_emergency_strobe(bool(_zesa_bridge.call("is_vault_red_strobe_active")))


func sabotage_fuel_valve(actor_id: String = "tendai", trigger_cut_immediately: bool = false) -> bool:
	_valve_sabotaged = true
	if _zesa_bridge != null:
		_zesa_bridge.call("sabotage_genset_diesel", true)
		if trigger_cut_immediately:
			_zesa_bridge.call("trigger_sabotaged_blackout", "valve_sabotage_" + actor_id)
	fuel_valve_sabotaged.emit(actor_id, ZesaBridgeScript.CONTAMINATED_DIESEL_S)
	return true


func is_fuel_valve_sabotaged() -> bool:
	return _valve_sabotaged


func unlock_vault_keypad(actor_id: String = "tendai", has_keycard: bool = false) -> bool:
	var blackout_bypass: bool = _red_strobe_active or (_zesa_bridge != null and not bool(_zesa_bridge.call("is_electric_fence_armed")))
	if not has_keycard and not blackout_bypass:
		return false
	_vault_unlocked = true
	vault_keypad_unlocked.emit(actor_id, blackout_bypass)
	return true


func is_vault_unlocked() -> bool:
	return _vault_unlocked


func set_vault_emergency_strobe(active: bool) -> void:
	_red_strobe_active = active
	_apply_lighting_state()


func is_vault_emergency_strobe_active() -> bool:
	return _red_strobe_active


func on_zesa_blackout(is_blackout: bool) -> void:
	set_vault_emergency_strobe(is_blackout)


func register_occupant(actor_id: String, zone_part: String = "subterranean_vault") -> void:
	_occupants[actor_id] = zone_part
	occupant_entered.emit(actor_id, zone_part)


func unregister_occupant(actor_id: String) -> void:
	if _occupants.has(actor_id):
		var part: String = str(_occupants[actor_id])
		_occupants.erase(actor_id)
		occupant_exited.emit(actor_id, part)


func get_occupant_count() -> int:
	return _occupants.size()


func has_occupant(actor_id: String) -> bool:
	return _occupants.has(actor_id)


func _cache_lights() -> void:
	_white_lights.clear()
	for p: NodePath in vault_white_light_paths:
		var l: OmniLight3D = get_node_or_null(p) as OmniLight3D
		if l != null:
			_white_lights.append(l)
	_red_strobes.clear()
	for p: NodePath in vault_red_strobe_paths:
		var s: OmniLight3D = get_node_or_null(p) as OmniLight3D
		if s != null:
			_red_strobes.append(s)
	_genset_light = get_node_or_null(genset_work_light_path) as OmniLight3D


func _apply_lighting_state() -> void:
	for wl: OmniLight3D in _white_lights:
		wl.visible = not _red_strobe_active
		wl.light_energy = 1.65 if not _red_strobe_active else 0.0
	for rs: OmniLight3D in _red_strobes:
		rs.visible = _red_strobe_active
		rs.light_color = Color(1.0, 0.08, 0.06, 1.0)
		rs.light_energy = 1.9 if _red_strobe_active else 0.0
	if _genset_light != null:
		_genset_light.light_energy = 0.35 if _red_strobe_active else 1.45
