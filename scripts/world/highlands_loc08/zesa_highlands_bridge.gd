# ==============================================================================
# No Way Home — LOC-08: Highlands ZESA Grid, 60kVA Genset & Electric Fence Bridge
# ------------------------------------------------------------------------------
# Integrates with SYS-02 (`ZesaGridController`) AND supports standalone headless
# simulation for LOC-08 tests:
#   - Exact 12.0 s ATS switchover blind spot (`ATS_BLIND_SPOT_S == 12.0`)
#   - Exact 90.0 s contaminated-diesel sabotaged blackout (`CONTAMINATED_DIESEL_S == 90.0`)
#   - Disarms the 3m electric durawall fence during blind spot & 90s blackout
#   - Switches Subterranean Vault from white mains/genset LEDs to red emergency strobe
#   - Maintains instant 0.0 s rooftop solar PV + LiFePO4 inverter on essential mansion loads
#   - Implements `zesa_listener` + `zesa_grid_controllers` cross-district bridge API
# ==============================================================================
class_name ZesaHighlandsBridge
extends Node3D

const ZesaGridScript = preload("res://scripts/systems/zesa_grid_controller.gd")

signal highlands_blackout_changed(is_blackout: bool, source: String, remaining_s: float)
signal electric_fence_state_changed(armed: bool, reason: String)
signal vault_emergency_strobe_changed(active: bool)
signal ats_state_changed(state_name: String, blind_spot_active: bool, remaining_s: float)

const DISTRICT_HIGHLANDS_COMPOUND: String = "highlands_solar_compound"
const DISTRICT_HIGHLANDS_PARK: String = "highlands_park_market"
const GENSET_60KVA_ID: String = "highlands_mansion_60kva_genset"
const SOURCE_SOLAR_INVERTER: String = "solar_lifepo4_inverter"

const ATS_BLIND_SPOT_S: float = ZesaGridScript.GENERATOR_SWITCHOVER_BLIND_SPOT_S
const CONTAMINATED_DIESEL_S: float = ZesaGridScript.EXTENDED_BLACKOUT_S

@export var zesa_controller_path: NodePath = NodePath("")
@export var feeder_indicator_light_path: NodePath = NodePath("")
@export var electric_fence_beacon_path: NodePath = NodePath("")
@export var genset_status_light_path: NodePath = NodePath("")
@export var solar_inverter_light_path: NodePath = NodePath("")
@export var auto_register_districts: bool = true

var _zesa: Node = null
var _feeder_light: OmniLight3D = null
var _fence_beacon: OmniLight3D = null
var _genset_light: OmniLight3D = null
var _solar_light: OmniLight3D = null
var _mansion_node: Node = null

var _compound_source: String = ZesaGridScript.POWER_GRID
var _park_source: String = ZesaGridScript.POWER_GRID
var _diesel_contaminated: bool = false
var _ats_blind_spot_active: bool = false
var _ats_blind_spot_remaining_s: float = 0.0
var _sabotaged_blackout_active: bool = false
var _sabotaged_blackout_remaining_s: float = 0.0
var _manual_blackout_remaining_s: float = 0.0
var _electric_fence_armed: bool = true
var _vault_red_strobe_active: bool = false
var _solar_soc: float = 1.0
var _in_zesa_callback: bool = false


func _ready() -> void:
	add_to_group(&"zesa_power_consumer")
	add_to_group(&"zesa_listener")
	add_to_group(&"zesa_grid_controllers")
	add_to_group(&"highlands_zesa_bridge")
	_cache_lights()
	_bind_zesa_controller()
	_refresh_hardware_states("init")


func _process(delta: float) -> void:
	if delta > 0.0:
		advance_simulation(delta)


func register_mansion_node(node: Node) -> void:
	_mansion_node = node
	_sync_mansion_fence_nodes()


func bind_zesa_controller(controller: Node) -> void:
	_zesa = controller
	if _zesa != null:
		_register_and_connect_zesa()


# -----------------------------------------------------------------------------
# Public ZESA & Sabotage API (Compatible with SYS-02 & zesa_grid_controllers)
# -----------------------------------------------------------------------------

func sabotage_genset_diesel(contaminated: bool = true) -> void:
	_diesel_contaminated = contaminated
	if _zesa != null:
		_zesa.call("sabotage_diesel", GENSET_60KVA_ID, contaminated)


func refuel_genset() -> void:
	sabotage_genset_diesel(false)


func is_diesel_contaminated() -> bool:
	if _zesa != null:
		return bool(_zesa.call("is_diesel_contaminated", GENSET_60KVA_ID))
	return _diesel_contaminated


func trigger_zesa_load_shed(duration_seconds: float = 60.0) -> void:
	if _in_zesa_callback:
		return
	# When SYS-02 ZesaGridController broadcasts trigger_zesa_load_shed(0.0) to zesa_grid_controllers,
	# avoid re-triggering SYS-02 recursively.
	if _zesa != null and duration_seconds <= 0.0:
		return
	trigger_highlands_blackout(duration_seconds, "zesa_load_shed")


func trigger_highlands_blackout(duration_s: float = 60.0, reason: String = "manual") -> void:
	if _zesa != null:
		_in_zesa_callback = true
		_zesa.call("trigger_zesa_blackout", DISTRICT_HIGHLANDS_COMPOUND, duration_s, reason)
		_zesa.call("trigger_zesa_blackout", DISTRICT_HIGHLANDS_PARK, duration_s, reason)
		_in_zesa_callback = false
		return
	# Standalone deterministic state machine mirroring SYS-02 exact 12.0s / 90.0s timings
	_manual_blackout_remaining_s = maxf(duration_s, ATS_BLIND_SPOT_S)
	_compound_source = ZesaGridScript.POWER_NONE
	_park_source = ZesaGridScript.POWER_NONE
	_ats_blind_spot_active = true
	_ats_blind_spot_remaining_s = ATS_BLIND_SPOT_S
	_sabotaged_blackout_active = false
	_sabotaged_blackout_remaining_s = 0.0
	_refresh_hardware_states("ats_12s_switchover")
	ats_state_changed.emit("ats_switchover_blind_spot", true, ATS_BLIND_SPOT_S)
	highlands_blackout_changed.emit(true, _compound_source, ATS_BLIND_SPOT_S)


func trigger_sabotaged_blackout(reason: String = "M12_M13_contaminated_diesel") -> void:
	sabotage_genset_diesel(true)
	trigger_highlands_blackout(CONTAMINATED_DIESEL_S, reason)


func restore_zesa_grid() -> void:
	if _in_zesa_callback:
		return
	if _zesa != null:
		var src: String = str(_zesa.call("get_power_source", DISTRICT_HIGHLANDS_COMPOUND))
		if src != ZesaGridScript.POWER_NONE:
			_compound_source = src
			_ats_blind_spot_active = false
			_sabotaged_blackout_active = false
			_refresh_hardware_states("grid_restored")
			return
	_ats_blind_spot_active = false
	_ats_blind_spot_remaining_s = 0.0
	_sabotaged_blackout_active = false
	_sabotaged_blackout_remaining_s = 0.0
	_manual_blackout_remaining_s = 0.0
	_compound_source = ZesaGridScript.POWER_GRID
	_park_source = ZesaGridScript.POWER_GRID
	_refresh_hardware_states("grid_restored")
	ats_state_changed.emit("grid_restored", false, 0.0)
	highlands_blackout_changed.emit(false, _compound_source, 0.0)


func set_district_power(district_id: String, powered: bool) -> void:
	if district_id != DISTRICT_HIGHLANDS_COMPOUND and district_id != DISTRICT_HIGHLANDS_PARK:
		return
	var src: String = ZesaGridScript.POWER_GRID if powered else ZesaGridScript.POWER_NONE
	if _zesa != null:
		src = str(_zesa.call("get_power_source", district_id))
	_apply_district_power(district_id, src)


func advance_simulation(delta: float) -> void:
	if delta <= 0.0:
		return
	if _zesa != null:
		_in_zesa_callback = true
		_zesa.call("advance", delta)
		_in_zesa_callback = false
		return

	if _ats_blind_spot_active:
		_ats_blind_spot_remaining_s = maxf(_ats_blind_spot_remaining_s - delta, 0.0)
		if _ats_blind_spot_remaining_s <= 0.0:
			_ats_blind_spot_active = false
			if _diesel_contaminated:
				# 60kVA Genset stalls on contaminated diesel -> exact 90.0s extended blackout!
				_sabotaged_blackout_active = true
				_sabotaged_blackout_remaining_s = CONTAMINATED_DIESEL_S
				_compound_source = ZesaGridScript.POWER_NONE
				_refresh_hardware_states("diesel_contaminated_90s_blackout")
				ats_state_changed.emit("diesel_contaminated_blackout", true, CONTAMINATED_DIESEL_S)
				highlands_blackout_changed.emit(true, _compound_source, CONTAMINATED_DIESEL_S)
			else:
				# Clean diesel -> 60kVA Genset picks up load after 12.0s blind spot!
				_compound_source = ZesaGridScript.POWER_GENERATOR
				_refresh_hardware_states("genset_60kva_online")
				ats_state_changed.emit("genset_online", false, 0.0)
				highlands_blackout_changed.emit(false, _compound_source, 0.0)
	elif _sabotaged_blackout_active:
		_sabotaged_blackout_remaining_s = maxf(_sabotaged_blackout_remaining_s - delta, 0.0)
		if _sabotaged_blackout_remaining_s <= 0.0:
			_sabotaged_blackout_active = false
			_compound_source = ZesaGridScript.POWER_BYPASS
			_park_source = ZesaGridScript.POWER_GRID
			_refresh_hardware_states("utility_bypass_restored")
			ats_state_changed.emit("utility_bypass", false, 0.0)
			highlands_blackout_changed.emit(false, _compound_source, 0.0)
	elif _manual_blackout_remaining_s > 0.0:
		_manual_blackout_remaining_s = maxf(_manual_blackout_remaining_s - delta, 0.0)
		if _manual_blackout_remaining_s <= 0.0:
			restore_zesa_grid()


# -----------------------------------------------------------------------------
# State Queries
# -----------------------------------------------------------------------------

func is_electric_fence_armed() -> bool:
	return _electric_fence_armed


func is_vault_red_strobe_active() -> bool:
	return _vault_red_strobe_active


func is_ats_blind_spot_active() -> bool:
	if _zesa != null:
		return bool(_zesa.call("is_blind_spot_active", DISTRICT_HIGHLANDS_COMPOUND))
	return _ats_blind_spot_active


func is_sabotaged_blackout_active() -> bool:
	if _zesa != null:
		var snap: Dictionary = _zesa.call("get_state_snapshot", DISTRICT_HIGHLANDS_COMPOUND) as Dictionary
		return bool(snap.get("extended_blackout", false))
	return _sabotaged_blackout_active


func get_blackout_remaining_s() -> float:
	if _zesa != null:
		var blind_rem: float = float(_zesa.call("get_blind_spot_remaining", DISTRICT_HIGHLANDS_COMPOUND))
		if bool(_zesa.call("is_blind_spot_active", DISTRICT_HIGHLANDS_COMPOUND)) and blind_rem > 0.0:
			return blind_rem
		return float(_zesa.call("get_blackout_remaining", DISTRICT_HIGHLANDS_COMPOUND))
	if _ats_blind_spot_active:
		return _ats_blind_spot_remaining_s
	if _sabotaged_blackout_active:
		return _sabotaged_blackout_remaining_s
	return _manual_blackout_remaining_s


func is_solar_inverter_online() -> bool:
	return _solar_soc > 0.0


func get_power_snapshot() -> Dictionary:
	return {
		"compound_source": _compound_source,
		"park_source": _park_source,
		"electric_fence_armed": _electric_fence_armed,
		"vault_red_strobe_active": _vault_red_strobe_active,
		"ats_blind_spot_active": is_ats_blind_spot_active(),
		"sabotaged_blackout_active": is_sabotaged_blackout_active(),
		"diesel_contaminated": is_diesel_contaminated(),
		"remaining_s": get_blackout_remaining_s(),
		"ats_window_s": ATS_BLIND_SPOT_S,
		"contaminated_diesel_window_s": CONTAMINATED_DIESEL_S,
		"solar_inverter_online": is_solar_inverter_online(),
		"solar_soc": _solar_soc,
	}


# -----------------------------------------------------------------------------
# Internal Hardware & SYS-02 Wiring
# -----------------------------------------------------------------------------

func _cache_lights() -> void:
	_feeder_light = get_node_or_null(feeder_indicator_light_path) as OmniLight3D
	_fence_beacon = get_node_or_null(electric_fence_beacon_path) as OmniLight3D
	_genset_light = get_node_or_null(genset_status_light_path) as OmniLight3D
	_solar_light = get_node_or_null(solar_inverter_light_path) as OmniLight3D


func _bind_zesa_controller() -> void:
	if not zesa_controller_path.is_empty():
		_zesa = get_node_or_null(zesa_controller_path)
	if _zesa == null:
		var tree: SceneTree = get_tree()
		if tree != null:
			_zesa = tree.get_first_node_in_group(&"zesa_grid_controller")
	if _zesa != null:
		_register_and_connect_zesa()


func _register_and_connect_zesa() -> void:
	if auto_register_districts:
		if not bool(_zesa.call("has_district", DISTRICT_HIGHLANDS_COMPOUND)):
			var sched: Array = [[6.0, 9.0], [18.0, 22.0]]
			var genset: Dictionary = {
				"id": GENSET_60KVA_ID,
				"capacity_kva": 60.0,
				"diesel_contaminated": _diesel_contaminated,
			}
			_zesa.call("register_district", DISTRICT_HIGHLANDS_COMPOUND, sched, genset)
		if not bool(_zesa.call("has_district", DISTRICT_HIGHLANDS_PARK)):
			_zesa.call("register_district", DISTRICT_HIGHLANDS_PARK, [[18.0, 22.0]], {})

	if not _zesa.is_connected("district_power_changed", Callable(self, "_on_zesa_district_power_changed")):
		_zesa.connect("district_power_changed", Callable(self, "_on_zesa_district_power_changed"))
	if not _zesa.is_connected("switchover_started", Callable(self, "_on_zesa_switchover_started")):
		_zesa.connect("switchover_started", Callable(self, "_on_zesa_switchover_started"))
	if not _zesa.is_connected("generator_online", Callable(self, "_on_zesa_generator_online")):
		_zesa.connect("generator_online", Callable(self, "_on_zesa_generator_online"))
	if not _zesa.is_connected("generator_failed", Callable(self, "_on_zesa_generator_failed")):
		_zesa.connect("generator_failed", Callable(self, "_on_zesa_generator_failed"))


func _on_zesa_district_power_changed(district_id: String, _powered: bool, source: String) -> void:
	_apply_district_power(district_id, source)


func _on_zesa_switchover_started(district_id: String, _genset_id: String, blind_spot_s: float) -> void:
	if district_id != DISTRICT_HIGHLANDS_COMPOUND:
		return
	_ats_blind_spot_active = true
	_ats_blind_spot_remaining_s = blind_spot_s
	_compound_source = ZesaGridScript.POWER_NONE
	_refresh_hardware_states("ats_12s_switchover")
	ats_state_changed.emit("ats_switchover_blind_spot", true, blind_spot_s)
	highlands_blackout_changed.emit(true, _compound_source, blind_spot_s)


func _on_zesa_generator_online(district_id: String, _genset_id: String) -> void:
	if district_id != DISTRICT_HIGHLANDS_COMPOUND:
		return
	_ats_blind_spot_active = false
	_sabotaged_blackout_active = false
	_compound_source = ZesaGridScript.POWER_GENERATOR
	_refresh_hardware_states("genset_60kva_online")
	ats_state_changed.emit("genset_online", false, 0.0)
	highlands_blackout_changed.emit(false, _compound_source, 0.0)


func _on_zesa_generator_failed(district_id: String, _genset_id: String, _reason: String) -> void:
	if district_id != DISTRICT_HIGHLANDS_COMPOUND:
		return
	_ats_blind_spot_active = false
	_sabotaged_blackout_active = true
	_sabotaged_blackout_remaining_s = CONTAMINATED_DIESEL_S
	_compound_source = ZesaGridScript.POWER_NONE
	_refresh_hardware_states("diesel_contaminated_90s_blackout")
	ats_state_changed.emit("diesel_contaminated_blackout", true, CONTAMINATED_DIESEL_S)
	highlands_blackout_changed.emit(true, _compound_source, CONTAMINATED_DIESEL_S)


func _apply_district_power(district_id: String, source: String) -> void:
	if district_id == DISTRICT_HIGHLANDS_COMPOUND:
		_compound_source = source
		var is_dark: bool = source == ZesaGridScript.POWER_NONE
		if not is_dark:
			_ats_blind_spot_active = false
			_sabotaged_blackout_active = false
		_refresh_hardware_states("district_power_" + source)
		highlands_blackout_changed.emit(is_dark, source, get_blackout_remaining_s())
	elif district_id == DISTRICT_HIGHLANDS_PARK:
		_park_source = source


func _refresh_hardware_states(reason: String) -> void:
	var compound_powered: bool = _compound_source != ZesaGridScript.POWER_NONE
	var prev_fence: bool = _electric_fence_armed
	var prev_strobe: bool = _vault_red_strobe_active

	_electric_fence_armed = compound_powered
	_vault_red_strobe_active = not compound_powered

	if _feeder_light != null:
		_feeder_light.light_color = Color(0.22, 0.95, 0.42, 1.0) if compound_powered else Color(0.95, 0.16, 0.12, 1.0)
		_feeder_light.light_energy = 0.9 if compound_powered else 0.35

	if _fence_beacon != null:
		_fence_beacon.light_color = Color(1.0, 0.78, 0.12, 1.0) if _electric_fence_armed else Color(0.25, 0.25, 0.28, 1.0)
		_fence_beacon.light_energy = 1.25 if _electric_fence_armed else 0.0

	if _genset_light != null:
		if _compound_source == ZesaGridScript.POWER_GENERATOR:
			_genset_light.light_color = Color(1.0, 0.72, 0.18, 1.0)
			_genset_light.light_energy = 1.4
		elif _sabotaged_blackout_active:
			_genset_light.light_color = Color(1.0, 0.12, 0.10, 1.0)
			_genset_light.light_energy = 1.6
		else:
			_genset_light.light_energy = 0.0

	if _solar_light != null:
		_solar_light.light_color = Color(0.86, 0.95, 1.0, 1.0)
		_solar_light.light_energy = 1.05 if is_solar_inverter_online() else 0.0

	_sync_mansion_fence_nodes()

	if prev_fence != _electric_fence_armed:
		electric_fence_state_changed.emit(_electric_fence_armed, reason)
	if prev_strobe != _vault_red_strobe_active:
		vault_emergency_strobe_changed.emit(_vault_red_strobe_active)


func _sync_mansion_fence_nodes() -> void:
	if _mansion_node == null or not is_instance_valid(_mansion_node):
		return
	var hazard_area: Node = _mansion_node.get_node_or_null("ElectricFenceHazard")
	if hazard_area is Area3D:
		(hazard_area as Area3D).monitoring = _electric_fence_armed
		(hazard_area as Area3D).set_meta("fence_armed", _electric_fence_armed)
