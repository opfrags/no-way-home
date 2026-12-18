# ==============================================================================
# LOC-07: Mid-Ring West ZESA Grid Bridge & Inverter/Genset Controller
# Integrates with SYS-02 (`scripts/systems/zesa_grid_controller.gd`) and
# registers in `zesa_grid_controllers`, `zesa_listener`, and `zesa_power_consumer`.
#   - Enforces exact 12.0 s ATS switchover blind spot on Avondale commercial
#     genset and 90.0 s extended blackout when diesel is contaminated (sabotage).
#   - Provides instant 0.0 s hybrid LiFePO4 inverter kick-in for Mai Moyo's
#     garden flat during load-shedding / M25 blackout sequences.
#   - Controls Mid-Ring West arcade, dealership floodlight & courtyard ZESA lights.
# ==============================================================================
class_name ZesaMidRingWestBridge
extends Node3D

signal avondale_ats_state_changed(state: String, blind_spot_active: bool, remaining_s: float)
signal mai_moyo_inverter_changed(online: bool, source: String, soc: float)
signal district_blackout_toggled(is_blackout: bool)

const ZesaGridControllerScript = preload("res://scripts/systems/zesa_grid_controller.gd")

const DISTRICT_COMMERCIAL: String = "mid_ring_west_avondale_commercial"
const DISTRICT_RESIDENTIAL: String = "mid_ring_west_avondale_residential"
const GENSET_AVONDALE_ID: String = "avondale_shopping_genset_250kva"
const SOURCE_INVERTER_BATTERY: String = "inverter_battery"

const POWER_NONE: String = "none"
const POWER_GRID: String = "grid"
const POWER_GENERATOR: String = "generator"
const POWER_BYPASS: String = "bypass"
const ATS_BLIND_SPOT_S: float = 12.0
const CONTAMINATED_DIESEL_S: float = 90.0

@export var zesa_controller_path: NodePath = NodePath("")
@export var feeder_beacon_light_path: NodePath = NodePath("AvondaleFeederCabinet/FeederBeaconLight")
@export var genset_status_light_path: NodePath = NodePath("AvondaleStandbyGenset/GensetStatusLight")
@export var inverter_beacon_light_path: NodePath = NodePath("MaiMoyoInverterMonitor/InverterStatusLight")
@export var auto_register_districts: bool = true
@export var inverter_drain_per_sec: float = 0.0010
@export var inverter_charge_per_sec: float = 0.0024

var _zesa: Node = null
var _feeder_light: OmniLight3D = null
var _genset_light: OmniLight3D = null
var _inverter_light: OmniLight3D = null

var _commercial_source: String = POWER_GRID
var _residential_source: String = POWER_GRID
var _ats_blind_spot_active: bool = false
var _ats_remaining_s: float = 0.0
var _diesel_contaminated: bool = false
var _diesel_failed: bool = false
var _mai_moyo_soc: float = 0.98
var _mai_moyo_source: String = POWER_GRID
var _blackout_active: bool = false
var _in_zesa_callback: bool = false
var _ignore_next_zesa_restore: bool = false


func _ready() -> void:
	add_to_group(&"zesa_grid_controllers")
	add_to_group(&"zesa_power_consumer")
	add_to_group(&"zesa_listener")
	add_to_group(&"loc07_zesa_bridge")
	_feeder_light = get_node_or_null(feeder_beacon_light_path) as OmniLight3D
	_genset_light = get_node_or_null(genset_status_light_path) as OmniLight3D
	_inverter_light = get_node_or_null(inverter_beacon_light_path) as OmniLight3D
	_bind_zesa_controller()
	_refresh_visuals_and_lights()


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	if _ats_blind_spot_active and _zesa == null:
		_ats_remaining_s = maxf(_ats_remaining_s - delta, 0.0)
		if _ats_remaining_s <= 0.0:
			_finish_local_ats_switchover()
	_update_inverter_soc(delta)


func trigger_zesa_load_shed(duration_seconds: float = 60.0) -> void:
	if _in_zesa_callback:
		return
	if _zesa != null and _zesa.has_method("trigger_zesa_blackout") and duration_seconds > 0.0:
		_in_zesa_callback = true
		_zesa.call("trigger_zesa_blackout", DISTRICT_COMMERCIAL, duration_seconds, "loc07_load_shed")
		_zesa.call("trigger_zesa_blackout", DISTRICT_RESIDENTIAL, duration_seconds, "loc07_load_shed")
		_in_zesa_callback = false
		return
	# Standalone local simulation or external SYS-02 bridge broadcast (duration == 0.0)
	_blackout_active = true
	_residential_source = POWER_NONE
	_commercial_source = POWER_NONE
	_ats_blind_spot_active = true
	_ats_remaining_s = ATS_BLIND_SPOT_S
	_diesel_failed = false
	_refresh_visuals_and_lights()
	avondale_ats_state_changed.emit("ats_switchover_blind_spot", true, ATS_BLIND_SPOT_S)
	district_blackout_toggled.emit(true)


func restore_zesa_grid() -> void:
	if _in_zesa_callback:
		return
	if _ignore_next_zesa_restore:
		_ignore_next_zesa_restore = false
		_refresh_visuals_and_lights()
		return
	if _zesa != null and _zesa.has_method("restore_district"):
		_in_zesa_callback = true
		_zesa.call("restore_district", DISTRICT_COMMERCIAL, "loc07_restore")
		_zesa.call("restore_district", DISTRICT_RESIDENTIAL, "loc07_restore")
		_in_zesa_callback = false
	elif _zesa != null and _zesa.has_method("_end_blackout"):
		_in_zesa_callback = true
		_zesa.call("_end_blackout", DISTRICT_COMMERCIAL, "loc07_restore", POWER_GRID)
		_zesa.call("_end_blackout", DISTRICT_RESIDENTIAL, "loc07_restore", POWER_GRID)
		_in_zesa_callback = false
	_blackout_active = false
	_ats_blind_spot_active = false
	_ats_remaining_s = 0.0
	_diesel_failed = false
	_commercial_source = POWER_GRID
	_residential_source = POWER_GRID
	_refresh_visuals_and_lights()
	avondale_ats_state_changed.emit("grid_restored", false, 0.0)
	district_blackout_toggled.emit(false)


func sabotage_avondale_diesel(contaminated: bool = true) -> void:
	_diesel_contaminated = contaminated
	if _zesa != null and _zesa.has_method("sabotage_diesel"):
		_zesa.call("sabotage_diesel", GENSET_AVONDALE_ID, contaminated)


func on_zesa_blackout(is_blackout: bool) -> void:
	if is_blackout:
		trigger_zesa_load_shed(60.0)
	else:
		restore_zesa_grid()


func set_district_power(district_id: String, powered: bool) -> void:
	if district_id != DISTRICT_COMMERCIAL and district_id != DISTRICT_RESIDENTIAL:
		return
	var src: String = POWER_GRID if powered else POWER_NONE
	if _zesa != null and _zesa.has_method("get_power_source"):
		src = str(_zesa.call("get_power_source", district_id))
	_apply_district_state(district_id, powered, src)


func is_ats_blind_spot_active() -> bool:
	if _zesa != null and _zesa.has_method("is_electronic_security_blind"):
		return bool(_zesa.call("is_electronic_security_blind", DISTRICT_COMMERCIAL))
	return _ats_blind_spot_active or _commercial_source == POWER_NONE


func is_mai_moyo_inverter_online() -> bool:
	return _mai_moyo_source != POWER_NONE


func get_power_snapshot() -> Dictionary:
	var rem: float = _ats_remaining_s
	if _zesa != null and _zesa.has_method("get_blind_spot_remaining"):
		rem = float(_zesa.call("get_blind_spot_remaining", DISTRICT_COMMERCIAL))
	return {
		"commercial_source": _commercial_source,
		"residential_source": _residential_source,
		"ats_blind_spot_active": _ats_blind_spot_active,
		"ats_remaining_s": rem,
		"diesel_contaminated": _diesel_contaminated,
		"diesel_failed": _diesel_failed,
		"mai_moyo_source": _mai_moyo_source,
		"mai_moyo_soc": _mai_moyo_soc,
		"ats_window_s": ATS_BLIND_SPOT_S,
		"contaminated_diesel_window_s": CONTAMINATED_DIESEL_S,
	}


func _finish_local_ats_switchover() -> void:
	if _diesel_contaminated:
		_diesel_failed = true
		_ats_blind_spot_active = true
		_ats_remaining_s = CONTAMINATED_DIESEL_S
		_commercial_source = POWER_NONE
		_refresh_visuals_and_lights()
		avondale_ats_state_changed.emit("diesel_contaminated_blackout", true, CONTAMINATED_DIESEL_S)
	else:
		_ats_blind_spot_active = false
		_commercial_source = POWER_GENERATOR
		_refresh_visuals_and_lights()
		avondale_ats_state_changed.emit("genset_online", false, 0.0)


func _bind_zesa_controller() -> void:
	if not zesa_controller_path.is_empty():
		_zesa = get_node_or_null(zesa_controller_path)
	if _zesa == null:
		var tree: SceneTree = get_tree()
		if tree != null:
			_zesa = tree.get_first_node_in_group("zesa_grid_controller")
	if _zesa == null or not (_zesa is ZesaGridControllerScript):
		return

	if auto_register_districts:
		var sched: Array = [[5.0, 7.5], [18.0, 21.5]]
		if not bool(_zesa.call("has_district", DISTRICT_RESIDENTIAL)):
			_zesa.call("register_district", DISTRICT_RESIDENTIAL, sched, {})
		if not bool(_zesa.call("has_district", DISTRICT_COMMERCIAL)):
			var genset: Dictionary = {
				"id": GENSET_AVONDALE_ID,
				"capacity_kva": 250.0,
				"diesel_contaminated": _diesel_contaminated,
			}
			_zesa.call("register_district", DISTRICT_COMMERCIAL, sched, genset)

	if not _zesa.is_connected("district_power_changed", Callable(self, "_on_district_power_changed")):
		_zesa.connect("district_power_changed", Callable(self, "_on_district_power_changed"))
	if not _zesa.is_connected("switchover_started", Callable(self, "_on_switchover_started")):
		_zesa.connect("switchover_started", Callable(self, "_on_switchover_started"))
	if not _zesa.is_connected("generator_online", Callable(self, "_on_generator_online")):
		_zesa.connect("generator_online", Callable(self, "_on_generator_online"))
	if not _zesa.is_connected("generator_failed", Callable(self, "_on_generator_failed")):
		_zesa.connect("generator_failed", Callable(self, "_on_generator_failed"))
	if not _zesa.is_connected("blind_spot_changed", Callable(self, "_on_blind_spot_changed")):
		_zesa.connect("blind_spot_changed", Callable(self, "_on_blind_spot_changed"))


func _on_district_power_changed(district_id: String, powered: bool, source: String) -> void:
	_apply_district_state(district_id, powered, source)


func _on_switchover_started(district_id: String, _genset_id: String, blind_spot_s: float) -> void:
	if district_id != DISTRICT_COMMERCIAL:
		return
	_ats_blind_spot_active = true
	_ats_remaining_s = blind_spot_s
	_diesel_failed = false
	_commercial_source = POWER_NONE
	_refresh_visuals_and_lights()
	avondale_ats_state_changed.emit("ats_switchover_blind_spot", true, blind_spot_s)


func _on_generator_online(district_id: String, _genset_id: String) -> void:
	if district_id != DISTRICT_COMMERCIAL:
		return
	_ats_blind_spot_active = false
	_ats_remaining_s = 0.0
	_diesel_failed = false
	_commercial_source = POWER_GENERATOR
	_refresh_visuals_and_lights()
	avondale_ats_state_changed.emit("genset_online", false, 0.0)


func _on_generator_failed(district_id: String, _genset_id: String, _reason: String) -> void:
	if district_id != DISTRICT_COMMERCIAL:
		return
	_ats_blind_spot_active = true
	_ats_remaining_s = CONTAMINATED_DIESEL_S
	_diesel_failed = true
	_commercial_source = POWER_NONE
	_refresh_visuals_and_lights()
	avondale_ats_state_changed.emit("diesel_contaminated_blackout", true, CONTAMINATED_DIESEL_S)


func _on_blind_spot_changed(district_id: String, active: bool) -> void:
	if district_id != DISTRICT_COMMERCIAL:
		return
	_ats_blind_spot_active = active
	_refresh_visuals_and_lights()


func _apply_district_state(district_id: String, powered: bool, source: String) -> void:
	if district_id == DISTRICT_RESIDENTIAL:
		_residential_source = source
		_blackout_active = not powered
		district_blackout_toggled.emit(_blackout_active)
	elif district_id == DISTRICT_COMMERCIAL:
		_commercial_source = source
		if source == POWER_GENERATOR:
			_ignore_next_zesa_restore = true
	_refresh_visuals_and_lights()


func _refresh_visuals_and_lights() -> void:
	var res_grid_up: bool = _residential_source == POWER_GRID or _residential_source == POWER_BYPASS
	var comm_up: bool = _commercial_source != POWER_NONE

	# Instant 0.0 s Mai Moyo LiFePO4 inverter takeover
	var next_moyo: String = POWER_GRID if res_grid_up else (SOURCE_INVERTER_BATTERY if _mai_moyo_soc > 0.0 else POWER_NONE)
	if next_moyo != _mai_moyo_source:
		_mai_moyo_source = next_moyo
		mai_moyo_inverter_changed.emit(_mai_moyo_source != POWER_NONE, _mai_moyo_source, _mai_moyo_soc)

	if _feeder_light != null:
		_feeder_light.light_color = Color(0.24, 0.94, 0.45, 1.0) if res_grid_up else Color(0.95, 0.22, 0.16, 1.0)
		_feeder_light.light_energy = 0.95 if res_grid_up else 0.30
	if _genset_light != null:
		if _commercial_source == POWER_GENERATOR:
			_genset_light.light_color = Color(1.0, 0.72, 0.24, 1.0)
			_genset_light.light_energy = 1.25
		elif _diesel_failed:
			_genset_light.light_color = Color(1.0, 0.14, 0.14, 1.0)
			_genset_light.light_energy = 0.45
		else:
			_genset_light.light_energy = 0.0
	if _inverter_light != null:
		_inverter_light.light_color = Color(0.84, 0.96, 1.0, 1.0) if _mai_moyo_source == SOURCE_INVERTER_BATTERY else Color(0.32, 0.92, 0.56, 1.0)
		_inverter_light.light_energy = 1.15 if _mai_moyo_source != POWER_NONE else 0.0

	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group(&"mid_ring_west_zesa_lights"):
		if node is Light3D and not node.is_in_group(&"zesa_backup_power"):
			(node as Light3D).visible = comm_up
	for interior: Node in tree.get_nodes_in_group(&"mai_moyo_interior"):
		if interior.has_method("set_zesa_blackout"):
			interior.call("set_zesa_blackout", not res_grid_up)


func _update_inverter_soc(delta: float) -> void:
	if _mai_moyo_source == SOURCE_INVERTER_BATTERY:
		_mai_moyo_soc = maxf(_mai_moyo_soc - inverter_drain_per_sec * delta, 0.0)
		if _mai_moyo_soc <= 0.0:
			_refresh_visuals_and_lights()
	elif _mai_moyo_source == POWER_GRID and _mai_moyo_soc < 1.0:
		_mai_moyo_soc = minf(_mai_moyo_soc + inverter_charge_per_sec * delta, 1.0)
