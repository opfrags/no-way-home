## =============================================================================
## No Way Home — LOC02-A08: Avenues ZESA Residential Grid & Inverter/Genset Hook
## -----------------------------------------------------------------------------
## Zone: ZoneRoot_Avenues (Harare, Zimbabwe) | Engine: Godot 4.3 Forward+
## Integrates with SYS-02 (`scripts/systems/zesa_grid_controller.gd`):
##   - Enforces the exact 12.0 s ATS switchover blind spot and 90.0 s
##     contaminated diesel window on genset-backed blocks (Baines Clinic &
##     Fife Ave Medical Strip).
##   - Provides instant (0.0 s) solar/LiFePO4 battery inverter kick-in for
##     Flat 3B Safehouse and King's Cutz with state-of-charge tracking.
##   - Smoothly dims Avenues stairwell OmniLight3D fixtures across mains,
##     genset, and emergency trickle-battery states.
## =============================================================================
class_name ZesaAvenuesBridge
extends Node3D

signal inverter_state_changed(site_id: String, online: bool, source: String, soc: float)
signal baines_ats_state_changed(state: String, blind_spot_active: bool, remaining_s: float)

const DISTRICT_AVENUES_RESIDENTIAL: String = "avenues_residential"
const DISTRICT_BAINES_MEDICAL: String = "avenues_baines_medical"
const GENSET_BAINES_ID: String = "avenues_baines_genset"
const SITE_FLAT_3B: String = "flat_3b_safehouse"
const SITE_KINGS_CUTZ: String = "kings_cutz"
const SOURCE_INVERTER_BATTERY: String = "inverter_battery"

const ATS_BLIND_SPOT_S: float = ZesaGridController.GENERATOR_SWITCHOVER_BLIND_SPOT_S
const CONTAMINATED_DIESEL_S: float = ZesaGridController.EXTENDED_BLACKOUT_S

const STAIRWELL_ENERGY_MAINS: float = 1.35
const STAIRWELL_ENERGY_GENSET: float = 0.92
const STAIRWELL_ENERGY_EMERGENCY: float = 0.22
const STAIRWELL_COLOR_MAINS: Color = Color(1.0, 0.93, 0.80, 1.0)
const STAIRWELL_COLOR_EMERGENCY: Color = Color(1.0, 0.62, 0.24, 1.0)

@export var zesa_controller_path: NodePath = NodePath("")
@export var feeder_breaker_path: NodePath = NodePath("")
@export var feeder_indicator_light_path: NodePath = NodePath("")
@export var baines_clinic_genset_path: NodePath = NodePath("")
@export var baines_genset_light_path: NodePath = NodePath("")
@export var fife_ave_genset_path: NodePath = NodePath("")
@export var fife_genset_light_path: NodePath = NodePath("")
@export var flat_3b_inverter_path: NodePath = NodePath("")
@export var flat_3b_inverter_light_path: NodePath = NodePath("")
@export var kings_cutz_inverter_path: NodePath = NodePath("")
@export var kings_cutz_inverter_light_path: NodePath = NodePath("")
@export var stairwell_light_paths: Array[NodePath] = []

@export var auto_register_districts: bool = true
@export var inverter_drain_per_sec: float = 0.0012
@export var inverter_charge_per_sec: float = 0.0025
@export var stairwell_dim_speed: float = 4.5

var _zesa: ZesaGridController = null
var _feeder_light: OmniLight3D = null
var _baines_light: OmniLight3D = null
var _fife_light: OmniLight3D = null
var _flat_3b_light: OmniLight3D = null
var _kings_cutz_light: OmniLight3D = null
var _stairwell_lights: Array[OmniLight3D] = []

var _residential_source: String = ZesaGridController.POWER_GRID
var _baines_source: String = ZesaGridController.POWER_GRID
var _baines_blind_spot: bool = false
var _baines_diesel_failed: bool = false

var _flat_3b_soc: float = 1.0
var _kings_cutz_soc: float = 1.0
var _flat_3b_source: String = ZesaGridController.POWER_GRID
var _kings_cutz_source: String = ZesaGridController.POWER_GRID
var _stairwell_target_energy: float = STAIRWELL_ENERGY_MAINS
var _stairwell_target_color: Color = STAIRWELL_COLOR_MAINS
var _cutover_flicker_s: float = 0.0


func _ready() -> void:
	add_to_group("zesa_power_consumer")
	add_to_group("avenues_zesa_bridge")
	_cache_nodes()
	_bind_zesa_controller()
	_sync_from_controller()


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	_update_inverter_batteries(delta)
	_update_stairwell_lights(delta)


func set_district_power(district_id: String, powered: bool) -> void:
	if district_id != DISTRICT_AVENUES_RESIDENTIAL and district_id != DISTRICT_BAINES_MEDICAL:
		return
	var source: String = ZesaGridController.POWER_GRID if powered else ZesaGridController.POWER_NONE
	if _zesa != null:
		source = _zesa.get_power_source(district_id)
	_apply_district_state(district_id, powered, source)


func trigger_avenues_blackout(duration_s: float = 60.0, reason: String = "manual") -> void:
	if _zesa == null:
		return
	_zesa.trigger_zesa_blackout(DISTRICT_AVENUES_RESIDENTIAL, duration_s, reason)
	_zesa.trigger_zesa_blackout(DISTRICT_BAINES_MEDICAL, duration_s, reason)


func sabotage_baines_diesel(contaminated: bool = true) -> void:
	if _zesa == null:
		return
	_zesa.sabotage_diesel(GENSET_BAINES_ID, contaminated)


func is_baines_ats_blind() -> bool:
	if _zesa != null:
		return _zesa.is_electronic_security_blind(DISTRICT_BAINES_MEDICAL)
	return _baines_blind_spot or _baines_source == ZesaGridController.POWER_NONE


func is_inverter_online(site_id: String) -> bool:
	if site_id == SITE_FLAT_3B:
		return _flat_3b_source != ZesaGridController.POWER_NONE
	if site_id == SITE_KINGS_CUTZ:
		return _kings_cutz_source != ZesaGridController.POWER_NONE
	return false


func get_avenues_power_snapshot() -> Dictionary:
	var ats_rem: float = 0.0
	if _zesa != null:
		ats_rem = _zesa.get_blind_spot_remaining(DISTRICT_BAINES_MEDICAL)
	return {
		"residential_source": _residential_source,
		"baines_source": _baines_source,
		"baines_blind_spot": _baines_blind_spot,
		"baines_blind_spot_remaining_s": ats_rem,
		"baines_diesel_failed": _baines_diesel_failed,
		"flat_3b_source": _flat_3b_source,
		"flat_3b_soc": _flat_3b_soc,
		"kings_cutz_source": _kings_cutz_source,
		"kings_cutz_soc": _kings_cutz_soc,
		"ats_window_s": ATS_BLIND_SPOT_S,
		"contaminated_diesel_window_s": CONTAMINATED_DIESEL_S,
	}


func _cache_nodes() -> void:
	_feeder_light = get_node_or_null(feeder_indicator_light_path) as OmniLight3D
	_baines_light = get_node_or_null(baines_genset_light_path) as OmniLight3D
	_fife_light = get_node_or_null(fife_genset_light_path) as OmniLight3D
	_flat_3b_light = get_node_or_null(flat_3b_inverter_light_path) as OmniLight3D
	_kings_cutz_light = get_node_or_null(kings_cutz_inverter_light_path) as OmniLight3D
	_stairwell_lights.clear()
	for path: NodePath in stairwell_light_paths:
		var lamp: OmniLight3D = get_node_or_null(path) as OmniLight3D
		if lamp != null:
			_stairwell_lights.append(lamp)


func _bind_zesa_controller() -> void:
	if zesa_controller_path != NodePath(""):
		_zesa = get_node_or_null(zesa_controller_path) as ZesaGridController
	if _zesa == null:
		var tree: SceneTree = get_tree()
		if tree != null:
			_zesa = tree.get_first_node_in_group("zesa_grid_controller") as ZesaGridController
	if _zesa == null:
		return

	if auto_register_districts:
		if not _zesa.has_district(DISTRICT_AVENUES_RESIDENTIAL):
			var res_sched: Array = [[6.0, 9.0], [18.0, 22.0]]
			_zesa.register_district(DISTRICT_AVENUES_RESIDENTIAL, res_sched, {})
		if not _zesa.has_district(DISTRICT_BAINES_MEDICAL):
			var med_sched: Array = [[6.0, 9.0], [18.0, 22.0]]
			var med_genset: Dictionary = {
				"id": GENSET_BAINES_ID,
				"capacity_kva": 350.0,
				"diesel_contaminated": false,
			}
			_zesa.register_district(DISTRICT_BAINES_MEDICAL, med_sched, med_genset)

	if not _zesa.district_power_changed.is_connected(_on_district_power_changed):
		_zesa.district_power_changed.connect(_on_district_power_changed)
	if not _zesa.switchover_started.is_connected(_on_switchover_started):
		_zesa.switchover_started.connect(_on_switchover_started)
	if not _zesa.generator_online.is_connected(_on_generator_online):
		_zesa.generator_online.connect(_on_generator_online)
	if not _zesa.generator_failed.is_connected(_on_generator_failed):
		_zesa.generator_failed.connect(_on_generator_failed)
	if not _zesa.blind_spot_changed.is_connected(_on_blind_spot_changed):
		_zesa.blind_spot_changed.connect(_on_blind_spot_changed)


func _sync_from_controller() -> void:
	if _zesa != null:
		_residential_source = _zesa.get_power_source(DISTRICT_AVENUES_RESIDENTIAL)
		_baines_source = _zesa.get_power_source(DISTRICT_BAINES_MEDICAL)
		_baines_blind_spot = _zesa.is_blind_spot_active(DISTRICT_BAINES_MEDICAL)
	_refresh_visuals_and_inverters()


func _on_district_power_changed(district_id: String, powered: bool, source: String) -> void:
	_apply_district_state(district_id, powered, source)


func _on_switchover_started(district_id: String, _genset_id: String, blind_spot_s: float) -> void:
	if district_id != DISTRICT_BAINES_MEDICAL:
		return
	_baines_blind_spot = true
	_baines_diesel_failed = false
	_set_genset_beacons(0.0, Color(1.0, 0.35, 0.15, 1.0))
	baines_ats_state_changed.emit("ats_switchover_blind_spot", true, blind_spot_s)


func _on_generator_online(district_id: String, _genset_id: String) -> void:
	if district_id != DISTRICT_BAINES_MEDICAL:
		return
	_baines_blind_spot = false
	_baines_diesel_failed = false
	_baines_source = ZesaGridController.POWER_GENERATOR
	_set_genset_beacons(1.25, Color(1.0, 0.72, 0.25, 1.0))
	baines_ats_state_changed.emit("genset_online", false, 0.0)


func _on_generator_failed(district_id: String, _genset_id: String, _reason: String) -> void:
	if district_id != DISTRICT_BAINES_MEDICAL:
		return
	_baines_blind_spot = true
	_baines_diesel_failed = true
	_baines_source = ZesaGridController.POWER_NONE
	_set_genset_beacons(0.0, Color(1.0, 0.15, 0.15, 1.0))
	baines_ats_state_changed.emit("diesel_contaminated_blackout", true, CONTAMINATED_DIESEL_S)


func _on_blind_spot_changed(district_id: String, active: bool) -> void:
	if district_id != DISTRICT_BAINES_MEDICAL:
		return
	_baines_blind_spot = active
	if not active and _baines_source == ZesaGridController.POWER_GRID:
		_set_genset_beacons(0.0, Color(1.0, 0.72, 0.25, 1.0))
		baines_ats_state_changed.emit("grid_restored", false, 0.0)


func _apply_district_state(district_id: String, powered: bool, source: String) -> void:
	if district_id == DISTRICT_AVENUES_RESIDENTIAL:
		var was_mains: bool = _residential_source != ZesaGridController.POWER_NONE
		_residential_source = source
		if was_mains and not powered:
			_cutover_flicker_s = 1.2
		_refresh_visuals_and_inverters()
	elif district_id == DISTRICT_BAINES_MEDICAL:
		_baines_source = source
		if source == ZesaGridController.POWER_GRID or source == ZesaGridController.POWER_BYPASS:
			_baines_blind_spot = false
			_baines_diesel_failed = false
			_set_genset_beacons(0.0, Color(1.0, 0.72, 0.25, 1.0))
		elif source == ZesaGridController.POWER_GENERATOR:
			_set_genset_beacons(1.25, Color(1.0, 0.72, 0.25, 1.0))
		else:
			_set_genset_beacons(0.0, Color(1.0, 0.35, 0.15, 1.0))


func _refresh_visuals_and_inverters() -> void:
	var grid_up: bool = _residential_source == ZesaGridController.POWER_GRID or _residential_source == ZesaGridController.POWER_BYPASS
	if _feeder_light != null:
		_feeder_light.light_color = Color(0.25, 0.95, 0.45, 1.0) if grid_up else Color(0.95, 0.2, 0.15, 1.0)
		_feeder_light.light_energy = 0.85 if grid_up else 0.3

	# Instant 0.0 s battery inverter kick-in at Flat 3B Safehouse & King's Cutz
	var next_flat: String = _resolve_inverter_source(grid_up, _flat_3b_soc)
	if next_flat != _flat_3b_source:
		_flat_3b_source = next_flat
		inverter_state_changed.emit(SITE_FLAT_3B, _flat_3b_source != ZesaGridController.POWER_NONE, _flat_3b_source, _flat_3b_soc)
	var next_cutz: String = _resolve_inverter_source(grid_up, _kings_cutz_soc)
	if next_cutz != _kings_cutz_source:
		_kings_cutz_source = next_cutz
		inverter_state_changed.emit(SITE_KINGS_CUTZ, _kings_cutz_source != ZesaGridController.POWER_NONE, _kings_cutz_source, _kings_cutz_soc)

	_apply_inverter_lamp(_flat_3b_light, _flat_3b_source, 1.1)
	_apply_inverter_lamp(_kings_cutz_light, _kings_cutz_source, 1.15)

	if grid_up:
		_stairwell_target_energy = STAIRWELL_ENERGY_MAINS
		_stairwell_target_color = STAIRWELL_COLOR_MAINS
	elif _residential_source == ZesaGridController.POWER_GENERATOR:
		_stairwell_target_energy = STAIRWELL_ENERGY_GENSET
		_stairwell_target_color = STAIRWELL_COLOR_MAINS
	else:
		_stairwell_target_energy = STAIRWELL_ENERGY_EMERGENCY
		_stairwell_target_color = STAIRWELL_COLOR_EMERGENCY


func _resolve_inverter_source(grid_up: bool, soc: float) -> String:
	if grid_up:
		return ZesaGridController.POWER_GRID
	if soc > 0.0:
		return SOURCE_INVERTER_BATTERY
	return ZesaGridController.POWER_NONE


func _apply_inverter_lamp(lamp: OmniLight3D, source: String, base_energy: float) -> void:
	if lamp == null:
		return
	if source == ZesaGridController.POWER_GRID:
		lamp.light_color = Color(0.95, 0.98, 1.0, 1.0)
		lamp.light_energy = base_energy
	elif source == SOURCE_INVERTER_BATTERY:
		lamp.light_color = Color(0.86, 0.96, 1.0, 1.0)
		lamp.light_energy = base_energy * 0.92
	else:
		lamp.light_energy = 0.0


func _set_genset_beacons(energy: float, color: Color) -> void:
	if _baines_light != null:
		_baines_light.light_color = color
		_baines_light.light_energy = energy
	if _fife_light != null:
		_fife_light.light_color = color
		_fife_light.light_energy = energy


func _update_inverter_batteries(delta: float) -> void:
	if _flat_3b_source == SOURCE_INVERTER_BATTERY:
		_flat_3b_soc = maxf(_flat_3b_soc - inverter_drain_per_sec * delta, 0.0)
		if _flat_3b_soc <= 0.0:
			_refresh_visuals_and_inverters()
	elif _flat_3b_source == ZesaGridController.POWER_GRID and _flat_3b_soc < 1.0:
		_flat_3b_soc = minf(_flat_3b_soc + inverter_charge_per_sec * delta, 1.0)

	if _kings_cutz_source == SOURCE_INVERTER_BATTERY:
		_kings_cutz_soc = maxf(_kings_cutz_soc - inverter_drain_per_sec * delta, 0.0)
		if _kings_cutz_soc <= 0.0:
			_refresh_visuals_and_inverters()
	elif _kings_cutz_source == ZesaGridController.POWER_GRID and _kings_cutz_soc < 1.0:
		_kings_cutz_soc = minf(_kings_cutz_soc + inverter_charge_per_sec * delta, 1.0)


func _update_stairwell_lights(delta: float) -> void:
	var flicker_mult: float = 1.0
	if _cutover_flicker_s > 0.0:
		_cutover_flicker_s = maxf(_cutover_flicker_s - delta, 0.0)
		flicker_mult = 0.65 + 0.35 * absf(sin(_cutover_flicker_s * 28.0))
	var step: float = clampf(stairwell_dim_speed * delta, 0.0, 1.0)
	for lamp: OmniLight3D in _stairwell_lights:
		lamp.light_energy = lerpf(lamp.light_energy, _stairwell_target_energy * flicker_mult, step)
		lamp.light_color = lamp.light_color.lerp(_stairwell_target_color, step)
