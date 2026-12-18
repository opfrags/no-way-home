# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Task:    LOC-09 | Borrowdale ZESA Grid, 12s ATS Switchover & 90s Sabotage Bridge
# Integrates with SYS-02 (ZesaGridController) + zesa_grid_controllers peer group:
#   - Registers borrowdale_village & borrowdale_brooke_estate (borrowdale_fortress_genset)
#   - Enforces exact 12.0 s ATS switchover blind spot & 90.0 s contaminated diesel window
#   - Provides standalone fallback state machine when run without an external SYS-02 node
#   - Instant (0.0 s) inverter battery failover for The Cellar Wine Bar
# ==============================================================================
class_name ZesaBorrowdaleBridge
extends Node3D

signal estate_ats_state_changed(state: String, blind_spot_active: bool, remaining_s: float)
signal wine_bar_inverter_changed(online: bool, source: String, soc: float)
signal borrowdale_power_changed(district_id: String, powered: bool, source: String)

const ZesaGridControllerScript = preload("res://scripts/systems/zesa_grid_controller.gd")

const DISTRICT_VILLAGE: String = "borrowdale_village"
const DISTRICT_BROOKE_ESTATE: String = "borrowdale_brooke_estate"
const GENSET_FORTRESS_ID: String = "borrowdale_fortress_genset"
const SOURCE_INVERTER_BATTERY: String = "inverter_battery"

const ATS_BLIND_SPOT_S: float = 12.0
const CONTAMINATED_DIESEL_S: float = 90.0
const POWER_NONE: String = "none"
const POWER_GRID: String = "grid"
const POWER_GENERATOR: String = "generator"

@export var zesa_controller_path: NodePath = NodePath("")
@export var village_feeder_light_path: NodePath = NodePath("BorrowdaleFeederKiosk/FeederStatusLight")
@export var fortress_genset_beacon_path: NodePath = NodePath("FortressBackupGenset/GensetStatusBeacon")
@export var wine_bar_inverter_light_path: NodePath = NodePath("WineBarInverterUnit/InverterBeacon")
@export var auto_register_districts: bool = true

var _zesa: Node = null
var _feeder_light: OmniLight3D = null
var _genset_beacon: OmniLight3D = null
var _inverter_light: OmniLight3D = null

var _village_source: String = POWER_GRID
var _estate_source: String = POWER_GRID
var _estate_blind_spot: bool = false
var _estate_blind_remaining_s: float = 0.0
var _estate_diesel_contaminated: bool = false
var _estate_diesel_failed: bool = false
var _estate_extended_remaining_s: float = 0.0
var _wine_bar_soc: float = 1.0
var _wine_bar_source: String = POWER_GRID


func _ready() -> void:
	add_to_group(&"zesa_listener")
	add_to_group(&"zesa_power_consumer")
	add_to_group(&"zesa_grid_controllers")
	add_to_group(&"borrowdale_zesa_bridge")
	_feeder_light = get_node_or_null(village_feeder_light_path) as OmniLight3D
	_genset_beacon = get_node_or_null(fortress_genset_beacon_path) as OmniLight3D
	_inverter_light = get_node_or_null(wine_bar_inverter_light_path) as OmniLight3D
	_bind_zesa_controller()
	_refresh_indicators()


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	advance_standalone(delta)


func advance_standalone(delta: float) -> void:
	if delta <= 0.0:
		return
	if _wine_bar_source == SOURCE_INVERTER_BATTERY:
		_wine_bar_soc = maxf(0.0, _wine_bar_soc - 0.001 * delta)
	else:
		_wine_bar_soc = minf(1.0, _wine_bar_soc + 0.002 * delta)

	if _zesa != null:
		return

	if _estate_blind_spot:
		_estate_blind_remaining_s = maxf(0.0, _estate_blind_remaining_s - delta)
		if _estate_blind_remaining_s <= 0.0:
			if _estate_diesel_contaminated:
				_estate_diesel_failed = true
				_estate_extended_remaining_s = CONTAMINATED_DIESEL_S
				_estate_source = POWER_NONE
				estate_ats_state_changed.emit("DIESEL_SABOTAGE_FAIL", true, _estate_extended_remaining_s)
				borrowdale_power_changed.emit(DISTRICT_BROOKE_ESTATE, false, _estate_source)
			else:
				_estate_blind_spot = false
				_estate_source = POWER_GENERATOR
				estate_ats_state_changed.emit("GENSET_ONLINE", false, 0.0)
				borrowdale_power_changed.emit(DISTRICT_BROOKE_ESTATE, true, _estate_source)
				_notify_gatehouse_and_fortress(false)
			_refresh_indicators()
	elif _estate_diesel_failed and _estate_extended_remaining_s > 0.0:
		_estate_extended_remaining_s = maxf(0.0, _estate_extended_remaining_s - delta)
		if _estate_extended_remaining_s <= 0.0:
			restore_zesa_grid()


func trigger_zesa_load_shed(duration_seconds: float = 60.0) -> void:
	trigger_borrowdale_blackout(duration_seconds, "load_shed")


func trigger_borrowdale_blackout(duration_s: float = 60.0, reason: String = "manual") -> void:
	if _zesa != null:
		_zesa.call("trigger_zesa_blackout", DISTRICT_VILLAGE, duration_s, reason)
		_zesa.call("trigger_zesa_blackout", DISTRICT_BROOKE_ESTATE, duration_s, reason)
		return
	_village_source = POWER_NONE
	_estate_source = POWER_NONE
	_estate_blind_spot = true
	_estate_blind_remaining_s = ATS_BLIND_SPOT_S
	_estate_diesel_failed = false
	_wine_bar_source = SOURCE_INVERTER_BATTERY if _wine_bar_soc > 0.01 else POWER_NONE
	estate_ats_state_changed.emit("ATS_SWITCHOVER_BLIND_SPOT", true, ATS_BLIND_SPOT_S)
	wine_bar_inverter_changed.emit(_wine_bar_source != POWER_NONE, _wine_bar_source, _wine_bar_soc)
	borrowdale_power_changed.emit(DISTRICT_VILLAGE, false, _village_source)
	borrowdale_power_changed.emit(DISTRICT_BROOKE_ESTATE, false, _estate_source)
	_notify_gatehouse_and_fortress(true)
	_refresh_indicators()


func sabotage_fortress_diesel(contaminated: bool = true) -> void:
	_estate_diesel_contaminated = contaminated
	if _zesa != null:
		_zesa.call("sabotage_diesel", GENSET_FORTRESS_ID, contaminated)


func restore_zesa_grid() -> void:
	if _zesa != null:
		_zesa.call("refuel_genset", GENSET_FORTRESS_ID)
	_village_source = POWER_GRID
	_estate_source = POWER_GRID
	_estate_blind_spot = false
	_estate_blind_remaining_s = 0.0
	_estate_diesel_failed = false
	_estate_extended_remaining_s = 0.0
	_wine_bar_source = POWER_GRID
	estate_ats_state_changed.emit("MAINS_GRID", false, 0.0)
	wine_bar_inverter_changed.emit(true, _wine_bar_source, _wine_bar_soc)
	borrowdale_power_changed.emit(DISTRICT_VILLAGE, true, _village_source)
	borrowdale_power_changed.emit(DISTRICT_BROOKE_ESTATE, true, _estate_source)
	_notify_gatehouse_and_fortress(false)
	_refresh_indicators()


func on_zesa_blackout(is_blackout: bool) -> void:
	if is_blackout:
		if not _estate_blind_spot and _estate_source == POWER_GRID:
			trigger_borrowdale_blackout(60.0, "zone_listener")
	else:
		if _estate_source != POWER_GRID or _estate_blind_spot:
			restore_zesa_grid()


func is_estate_ats_blind() -> bool:
	if _zesa != null:
		return bool(_zesa.call("is_electronic_security_blind", DISTRICT_BROOKE_ESTATE))
	return _estate_blind_spot or _estate_diesel_failed or _estate_source == POWER_NONE


func is_wine_bar_inverter_online() -> bool:
	return _wine_bar_source != POWER_NONE


func get_borrowdale_power_snapshot() -> Dictionary:
	return {
		"village_source": _village_source,
		"estate_source": _estate_source,
		"estate_blind_spot": is_estate_ats_blind(),
		"estate_blind_remaining_s": _estate_blind_remaining_s,
		"estate_diesel_contaminated": _estate_diesel_contaminated,
		"estate_diesel_failed": _estate_diesel_failed,
		"estate_extended_remaining_s": _estate_extended_remaining_s,
		"wine_bar_source": _wine_bar_source,
		"wine_bar_soc": _wine_bar_soc,
		"ats_window_s": ATS_BLIND_SPOT_S,
		"contaminated_diesel_window_s": CONTAMINATED_DIESEL_S,
	}


func _bind_zesa_controller() -> void:
	if not zesa_controller_path.is_empty():
		var candidate: Node = get_node_or_null(zesa_controller_path)
		if candidate != null and candidate is ZesaGridControllerScript:
			_zesa = candidate
	if _zesa == null:
		var tree: SceneTree = get_tree()
		if tree != null:
			var found: Node = tree.get_first_node_in_group(&"zesa_grid_controller")
			if found != null and found is ZesaGridControllerScript:
				_zesa = found
	if _zesa == null:
		return

	if auto_register_districts:
		if not bool(_zesa.call("has_district", DISTRICT_VILLAGE)):
			_zesa.call("register_district", DISTRICT_VILLAGE, [[7.0, 10.0], [18.0, 21.0]], {})
		if not bool(_zesa.call("has_district", DISTRICT_BROOKE_ESTATE)):
			var genset: Dictionary = {
				"id": GENSET_FORTRESS_ID,
				"capacity_kva": 500.0,
				"diesel_contaminated": _estate_diesel_contaminated,
			}
			_zesa.call("register_district", DISTRICT_BROOKE_ESTATE, [[7.0, 10.0], [18.0, 21.0]], genset)

	if _zesa.has_signal("district_power_changed") and not _zesa.is_connected("district_power_changed", _on_sys02_power_changed):
		_zesa.connect("district_power_changed", _on_sys02_power_changed)
	if _zesa.has_signal("blind_spot_changed") and not _zesa.is_connected("blind_spot_changed", _on_sys02_blind_spot_changed):
		_zesa.connect("blind_spot_changed", _on_sys02_blind_spot_changed)
	if _zesa.has_signal("generator_failed") and not _zesa.is_connected("generator_failed", _on_sys02_generator_failed):
		_zesa.connect("generator_failed", _on_sys02_generator_failed)


func _on_sys02_power_changed(district_id: String, powered: bool, source: String) -> void:
	if district_id == DISTRICT_VILLAGE:
		_village_source = source
		_wine_bar_source = source if powered else SOURCE_INVERTER_BATTERY
		wine_bar_inverter_changed.emit(true, _wine_bar_source, _wine_bar_soc)
		borrowdale_power_changed.emit(district_id, powered, source)
	elif district_id == DISTRICT_BROOKE_ESTATE:
		_estate_source = source
		borrowdale_power_changed.emit(district_id, powered, source)
		_notify_gatehouse_and_fortress(not powered)
	_refresh_indicators()


func _on_sys02_blind_spot_changed(district_id: String, active: bool) -> void:
	if district_id != DISTRICT_BROOKE_ESTATE:
		return
	_estate_blind_spot = active
	var rem: float = float(_zesa.call("get_blind_spot_remaining", district_id)) if _zesa != null else 0.0
	_estate_blind_remaining_s = rem
	estate_ats_state_changed.emit("ATS_BLIND_SPOT" if active else "ATS_SETTLED", active, rem)
	_notify_gatehouse_and_fortress(active)
	_refresh_indicators()


func _on_sys02_generator_failed(district_id: String, _genset_id: String, _reason: String) -> void:
	if district_id != DISTRICT_BROOKE_ESTATE:
		return
	_estate_diesel_failed = true
	_estate_extended_remaining_s = CONTAMINATED_DIESEL_S
	estate_ats_state_changed.emit("DIESEL_SABOTAGE_FAIL", true, CONTAMINATED_DIESEL_S)
	_notify_gatehouse_and_fortress(true)
	_refresh_indicators()


func _notify_gatehouse_and_fortress(blind_or_blackout: bool) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group(&"borrowdale_gatehouse"):
		if node.has_method("set_zesa_blind_spot"):
			node.call("set_zesa_blind_spot", blind_or_blackout)
	for node: Node in tree.get_nodes_in_group(&"borrowdale_board_fortress"):
		if node.has_method("set_zesa_blackout"):
			node.call("set_zesa_blackout", blind_or_blackout)


func _refresh_indicators() -> void:
	if _feeder_light != null:
		var grid_ok: bool = _village_source == POWER_GRID
		_feeder_light.light_color = Color(0.24, 0.95, 0.45, 1.0) if grid_ok else Color(0.95, 0.22, 0.16, 1.0)
	if _genset_beacon != null:
		var genset_on: bool = _estate_source == POWER_GENERATOR
		_genset_beacon.light_energy = 1.4 if genset_on else (0.9 if _estate_diesel_failed else 0.0)
		_genset_beacon.light_color = Color(1.0, 0.72, 0.24, 1.0) if genset_on else Color(1.0, 0.16, 0.12, 1.0)
	if _inverter_light != null:
		_inverter_light.light_energy = 1.2 if _wine_bar_source == SOURCE_INVERTER_BATTERY else 0.4
