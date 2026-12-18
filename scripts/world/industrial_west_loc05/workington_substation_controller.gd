## =============================================================================
## No Way Home — LOC-05: Workington ZESA Substation Controller
## -----------------------------------------------------------------------------
## Precinct: Workington ZESA 132kV/33kV Substation (Switchgear & Turbine Hall)
## Engine: Godot 4.3 Forward+ | Strict-Typed GDScript (Zero Warnings)
##
## Responsibilities:
##   - Bridges the Workington ZESA Substation to the global ZESA grid group
##     `zesa_grid_controllers` (with fallback discovery on `zesa_grid_controller`)
##     and registers `industrial_west_workington` with its daily load-shedding
##     schedule and standby turbine/diesel auxiliary unit.
##   - Drives switchgear breaker indicators, transformer yard corona hum,
##     turbine hall overhead sodium/mercury-vapor lighting, and red emergency
##     bulkhead fixtures during ZESA blackouts and the 12.0 s ATS blind spot.
##   - Exposes mission-ready sabotage hooks for M13 (`The Blackout Protocol`)
##     and M12 (`Diesel and Dust`): feeder trip, breaker sabotage, and auxiliary
##     diesel contamination (90.0 s extended blackout).
## =============================================================================
class_name WorkingtonSubstationController
extends Node3D

signal substation_power_changed(powered: bool, power_source: String)
signal switchgear_breaker_toggled(breaker_id: String, closed: bool)
signal turbine_hall_state_changed(running: bool, load_mw: float)
signal substation_sabotaged(sabotage_kind: String, duration_s: float)
signal ats_blind_spot_updated(active: bool, remaining_s: float)

const DISTRICT_ID: String = "industrial_west_workington"
const AUX_GENSET_ID: String = "workington_substation_aux_genset"
const GROUP_ZESA_CONTROLLERS_PLURAL: StringName = &"zesa_grid_controllers"
const GROUP_ZESA_CONTROLLER_SINGULAR: StringName = &"zesa_grid_controller"

const ATS_BLIND_SPOT_S: float = 12.0
const EXTENDED_BLACKOUT_S: float = 90.0
const NOMINAL_TURBINE_MW: float = 42.5

const POWER_GRID: String = "grid"
const POWER_GENERATOR: String = "generator"
const POWER_BYPASS: String = "bypass"
const POWER_NONE: String = "none"

const BREAKER_COLOR_CLOSED: Color = Color(0.22, 0.92, 0.45, 1.0)
const BREAKER_COLOR_TRIPPED: Color = Color(0.95, 0.18, 0.14, 1.0)
const BREAKER_COLOR_BLIND_SPOT: Color = Color(1.0, 0.58, 0.12, 1.0)

@export var zesa_controller_path: NodePath = NodePath("")
@export var auto_register_with_zesa: bool = true
@export var switchgear_light_paths: Array[NodePath] = []
@export var turbine_hall_light_paths: Array[NodePath] = []
@export var emergency_light_paths: Array[NodePath] = []
@export var breaker_indicator_paths: Array[NodePath] = []
@export var transformer_hum_audio_path: NodePath = NodePath("TransformerYard/TransformerHumAudio")
@export var turbine_hum_audio_path: NodePath = NodePath("TurbineHall/TurbineHallAudio")
@export var aux_genset_capacity_kva: float = 1250.0
@export var initial_grid_powered: bool = true

var _zesa_controller: Node = null
var _switchgear_lights: Array[Light3D] = []
var _turbine_lights: Array[Light3D] = []
var _emergency_lights: Array[Light3D] = []
var _breaker_indicators: Array[OmniLight3D] = []
var _transformer_audio: AudioStreamPlayer3D = null
var _turbine_audio: AudioStreamPlayer3D = null

var _breaker_states: Dictionary = {
	"feeder_132kv_north": true,
	"feeder_33kv_lytton": true,
	"feeder_33kv_southerton": true,
	"turbine_bus_tie": true,
}

var _powered: bool = true
var _power_source: String = POWER_GRID
var _blind_spot_active: bool = false
var _blind_spot_remaining_s: float = 0.0
var _local_blackout_remaining_s: float = 0.0
var _diesel_contaminated: bool = false
var _turbine_running: bool = true
var _turbine_load_mw: float = NOMINAL_TURBINE_MW


func _ready() -> void:
	add_to_group(GROUP_ZESA_CONTROLLERS_PLURAL)
	add_to_group(&"zesa_grid_listener")
	add_to_group(&"zesa_power_consumer")
	add_to_group(&"loc05_workington_substation")

	_powered = initial_grid_powered
	_power_source = POWER_GRID if initial_grid_powered else POWER_NONE
	_turbine_running = initial_grid_powered
	_turbine_load_mw = NOMINAL_TURBINE_MW if initial_grid_powered else 0.0

	_cache_scene_nodes()
	_bind_global_zesa_controller()
	_apply_substation_visuals()


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	if _zesa_controller == null:
		_step_standalone_fallback(delta)
	elif _blind_spot_active and _zesa_controller.has_method("get_blind_spot_remaining"):
		var rem: float = float(_zesa_controller.call("get_blind_spot_remaining", DISTRICT_ID))
		_blind_spot_remaining_s = maxf(rem, 0.0)


func set_district_power(district_id: String, powered: bool) -> void:
	if district_id != DISTRICT_ID:
		return
	var source: String = POWER_GRID if powered else POWER_NONE
	if _zesa_controller != null and _zesa_controller.has_method("get_power_source"):
		source = str(_zesa_controller.call("get_power_source", DISTRICT_ID))
	_update_power_state(powered, source)


func set_grid_powered(enabled: bool) -> void:
	_update_power_state(enabled, POWER_GRID if enabled else POWER_NONE)


func trigger_feeder_trip(duration_s: float = 60.0, reason: String = "m13_substation_trip") -> void:
	for breaker_key: Variant in _breaker_states.keys():
		_breaker_states[str(breaker_key)] = false
		switchgear_breaker_toggled.emit(str(breaker_key), false)

	if _zesa_controller != null and _zesa_controller.has_method("trigger_zesa_blackout"):
		_zesa_controller.call("trigger_zesa_blackout", DISTRICT_ID, duration_s, reason)
	else:
		_start_standalone_blackout(duration_s)

	substation_sabotaged.emit(reason, duration_s)


func sabotage_switchgear_feeder(duration_s: float = 90.0) -> void:
	_diesel_contaminated = true
	if _zesa_controller != null and _zesa_controller.has_method("sabotage_feeder"):
		_zesa_controller.call("sabotage_feeder", DISTRICT_ID, duration_s)
	elif _zesa_controller != null and _zesa_controller.has_method("sabotage_diesel"):
		_zesa_controller.call("sabotage_diesel", AUX_GENSET_ID, true)
		_zesa_controller.call("trigger_zesa_blackout", DISTRICT_ID, duration_s, "m13_switchgear_sabotage")
	else:
		_start_standalone_blackout(EXTENDED_BLACKOUT_S)

	for breaker_key: Variant in _breaker_states.keys():
		_breaker_states[str(breaker_key)] = false
		switchgear_breaker_toggled.emit(str(breaker_key), false)

	substation_sabotaged.emit("switchgear_and_diesel_sabotage", EXTENDED_BLACKOUT_S)


func sabotage_auxiliary_diesel(contaminated: bool = true) -> void:
	_diesel_contaminated = contaminated
	if _zesa_controller != null and _zesa_controller.has_method("sabotage_diesel"):
		_zesa_controller.call("sabotage_diesel", AUX_GENSET_ID, contaminated)
	substation_sabotaged.emit("diesel_contaminated" if contaminated else "diesel_refueled", EXTENDED_BLACKOUT_S if contaminated else 0.0)


func set_breaker_closed(breaker_id: String, closed: bool) -> void:
	if not _breaker_states.has(breaker_id):
		return
	_breaker_states[breaker_id] = closed
	switchgear_breaker_toggled.emit(breaker_id, closed)
	var all_open: bool = true
	for key: Variant in _breaker_states.keys():
		if bool(_breaker_states[str(key)]):
			all_open = false
			break
	if all_open and _powered:
		trigger_feeder_trip(60.0, "manual_all_breakers_open")
	elif not all_open and not _powered and _zesa_controller == null:
		_restore_standalone_grid()
	_apply_substation_visuals()


func is_substation_powered() -> bool:
	return _powered


func get_active_power_source() -> String:
	return _power_source


func is_blind_spot_active() -> bool:
	return _blind_spot_active


func get_substation_snapshot() -> Dictionary:
	return {
		"district_id": DISTRICT_ID,
		"aux_genset_id": AUX_GENSET_ID,
		"powered": _powered,
		"power_source": _power_source,
		"blind_spot_active": _blind_spot_active,
		"blind_spot_remaining_s": _blind_spot_remaining_s,
		"diesel_contaminated": _diesel_contaminated,
		"turbine_running": _turbine_running,
		"turbine_load_mw": _turbine_load_mw,
		"breakers": _breaker_states.duplicate(true),
		"bridged_to_global_zesa": _zesa_controller != null,
	}


func _cache_scene_nodes() -> void:
	_switchgear_lights.clear()
	for path: NodePath in switchgear_light_paths:
		var light_node: Light3D = get_node_or_null(path) as Light3D
		if light_node != null:
			_switchgear_lights.append(light_node)

	_turbine_lights.clear()
	for path: NodePath in turbine_hall_light_paths:
		var light_node: Light3D = get_node_or_null(path) as Light3D
		if light_node != null:
			_turbine_lights.append(light_node)

	_emergency_lights.clear()
	for path: NodePath in emergency_light_paths:
		var light_node: Light3D = get_node_or_null(path) as Light3D
		if light_node != null:
			_emergency_lights.append(light_node)

	_breaker_indicators.clear()
	for path: NodePath in breaker_indicator_paths:
		var indicator: OmniLight3D = get_node_or_null(path) as OmniLight3D
		if indicator != null:
			_breaker_indicators.append(indicator)

	_transformer_audio = get_node_or_null(transformer_hum_audio_path) as AudioStreamPlayer3D
	_turbine_audio = get_node_or_null(turbine_hum_audio_path) as AudioStreamPlayer3D


func _bind_global_zesa_controller() -> void:
	if zesa_controller_path != NodePath(""):
		var explicit_node: Node = get_node_or_null(zesa_controller_path)
		if explicit_node != null and explicit_node != self:
			_zesa_controller = explicit_node

	var tree: SceneTree = get_tree()
	if _zesa_controller == null and tree != null:
		for candidate: Node in tree.get_nodes_in_group(GROUP_ZESA_CONTROLLERS_PLURAL):
			if candidate != self and candidate.has_method("register_district"):
				_zesa_controller = candidate
				break

	if _zesa_controller == null and tree != null:
		for candidate: Node in tree.get_nodes_in_group(GROUP_ZESA_CONTROLLER_SINGULAR):
			if candidate != self and candidate.has_method("register_district"):
				_zesa_controller = candidate
				break

	if _zesa_controller == null:
		return

	if auto_register_with_zesa and _zesa_controller.has_method("has_district") and _zesa_controller.has_method("register_district"):
		var already_registered: bool = bool(_zesa_controller.call("has_district", DISTRICT_ID))
		if not already_registered:
			var schedule: Array = [[5.0, 8.0], [17.0, 21.0]]
			var genset: Dictionary = {
				"id": AUX_GENSET_ID,
				"capacity_kva": aux_genset_capacity_kva,
				"diesel_contaminated": _diesel_contaminated,
			}
			_zesa_controller.call("register_district", DISTRICT_ID, schedule, genset)

	_connect_zesa_signal(&"district_power_changed", _on_global_district_power_changed)
	_connect_zesa_signal(&"switchover_started", _on_global_switchover_started)
	_connect_zesa_signal(&"generator_online", _on_global_generator_online)
	_connect_zesa_signal(&"generator_failed", _on_global_generator_failed)
	_connect_zesa_signal(&"blind_spot_changed", _on_global_blind_spot_changed)

	if _zesa_controller.has_method("is_powered") and _zesa_controller.has_method("get_power_source"):
		var is_up: bool = bool(_zesa_controller.call("is_powered", DISTRICT_ID))
		var src: String = str(_zesa_controller.call("get_power_source", DISTRICT_ID))
		_update_power_state(is_up, src)


func _connect_zesa_signal(signal_name: StringName, handler: Callable) -> void:
	if _zesa_controller == null or not _zesa_controller.has_signal(signal_name):
		return
	if not _zesa_controller.is_connected(signal_name, handler):
		_zesa_controller.connect(signal_name, handler)


func _on_global_district_power_changed(district_id: String, powered: bool, source: String) -> void:
	if district_id != DISTRICT_ID:
		return
	_update_power_state(powered, source)


func _on_global_switchover_started(district_id: String, _genset_id: String, blind_spot_s: float) -> void:
	if district_id != DISTRICT_ID:
		return
	_blind_spot_active = true
	_blind_spot_remaining_s = blind_spot_s
	ats_blind_spot_updated.emit(true, blind_spot_s)
	_update_power_state(false, POWER_NONE)


func _on_global_generator_online(district_id: String, _genset_id: String) -> void:
	if district_id != DISTRICT_ID:
		return
	_blind_spot_active = false
	_blind_spot_remaining_s = 0.0
	ats_blind_spot_updated.emit(false, 0.0)
	_update_power_state(true, POWER_GENERATOR)


func _on_global_generator_failed(district_id: String, _genset_id: String, _reason: String) -> void:
	if district_id != DISTRICT_ID:
		return
	_blind_spot_active = true
	_blind_spot_remaining_s = EXTENDED_BLACKOUT_S
	ats_blind_spot_updated.emit(true, EXTENDED_BLACKOUT_S)
	_update_power_state(false, POWER_NONE)


func _on_global_blind_spot_changed(district_id: String, active: bool) -> void:
	if district_id != DISTRICT_ID:
		return
	_blind_spot_active = active
	if not active:
		_blind_spot_remaining_s = 0.0
	ats_blind_spot_updated.emit(active, _blind_spot_remaining_s)
	_apply_substation_visuals()


func _update_power_state(powered: bool, power_source: String) -> void:
	_powered = powered
	_power_source = power_source
	_turbine_running = powered and (power_source == POWER_GRID or power_source == POWER_BYPASS)
	_turbine_load_mw = NOMINAL_TURBINE_MW if _turbine_running else (8.5 if power_source == POWER_GENERATOR else 0.0)
	if powered and power_source == POWER_GRID:
		for key: Variant in _breaker_states.keys():
			_breaker_states[str(key)] = true
	_apply_substation_visuals()
	turbine_hall_state_changed.emit(_turbine_running, _turbine_load_mw)
	substation_power_changed.emit(_powered, _power_source)


func _apply_substation_visuals() -> void:
	for light_node: Light3D in _switchgear_lights:
		light_node.visible = _powered
	for light_node: Light3D in _turbine_lights:
		light_node.visible = _powered
		light_node.light_energy = 2.6 if _power_source == POWER_GRID else 1.4
	for em_light: Light3D in _emergency_lights:
		em_light.visible = not _powered

	var indicator_color: Color = BREAKER_COLOR_CLOSED
	if _blind_spot_active:
		indicator_color = BREAKER_COLOR_BLIND_SPOT
	elif not _powered:
		indicator_color = BREAKER_COLOR_TRIPPED

	for indicator: OmniLight3D in _breaker_indicators:
		indicator.light_color = indicator_color
		indicator.light_energy = 1.6 if _powered else 2.2

	if _transformer_audio != null and _transformer_audio.stream != null:
		if _powered and not _transformer_audio.playing:
			_transformer_audio.play()
		elif not _powered and _transformer_audio.playing:
			_transformer_audio.stop()

	if _turbine_audio != null and _turbine_audio.stream != null:
		if _turbine_running and not _turbine_audio.playing:
			_turbine_audio.play()
		elif not _turbine_running and _turbine_audio.playing:
			_turbine_audio.stop()


func _start_standalone_blackout(duration_s: float) -> void:
	_blind_spot_active = true
	_blind_spot_remaining_s = ATS_BLIND_SPOT_S
	_local_blackout_remaining_s = maxf(duration_s, ATS_BLIND_SPOT_S)
	ats_blind_spot_updated.emit(true, _blind_spot_remaining_s)
	_update_power_state(false, POWER_NONE)


func _restore_standalone_grid() -> void:
	_blind_spot_active = false
	_blind_spot_remaining_s = 0.0
	_local_blackout_remaining_s = 0.0
	ats_blind_spot_updated.emit(false, 0.0)
	_update_power_state(true, POWER_GRID)


func _step_standalone_fallback(delta: float) -> void:
	if _local_blackout_remaining_s <= 0.0:
		return
	_local_blackout_remaining_s = maxf(_local_blackout_remaining_s - delta, 0.0)
	if _blind_spot_active:
		_blind_spot_remaining_s = maxf(_blind_spot_remaining_s - delta, 0.0)
		if _blind_spot_remaining_s <= 0.0:
			if _diesel_contaminated:
				_blind_spot_remaining_s = _local_blackout_remaining_s
			else:
				_blind_spot_active = false
				ats_blind_spot_updated.emit(false, 0.0)
				_update_power_state(true, POWER_GENERATOR)
	if _local_blackout_remaining_s <= 0.0:
		_restore_standalone_grid()
