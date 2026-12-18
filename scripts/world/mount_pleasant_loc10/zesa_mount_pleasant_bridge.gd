# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Zone:    LOC-10 (ZoneRoot_MountPleasant — Mount Pleasant Megachurch Complex)
# File:    res://scripts/world/mount_pleasant_loc10/zesa_mount_pleasant_bridge.gd
# Role:    SYS-02 ZesaGridController bridge + zesa_grid_controllers / zesa_listener
#          controller enforcing exact 12.0 s ATS switchover blind spot and 90.0 s
#          contaminated-diesel blackout for the 350 kVA Megachurch standby genset.
#          Automatically engages emergency red vault & choir exit lamps on blackout.
# ==============================================================================
class_name ZesaMountPleasantBridge
extends Node3D

signal megachurch_power_changed(powered: bool, source: String, blind_spot_active: bool)
signal ats_switchover_state_changed(state_name: String, blind_spot_active: bool, remaining_s: float)

const ZesaGridScript = preload("res://scripts/systems/zesa_grid_controller.gd")
const DISTRICT_MOUNT_PLEASANT: String = "mount_pleasant_megachurch"
const GENSET_MEGACHURCH_ID: String = "mount_pleasant_350kva_genset"
const ATS_BLIND_SPOT_S: float = 12.0
const CONTAMINATED_DIESEL_S: float = 90.0
const POWER_NONE: String = "none"
const POWER_GRID: String = "grid"
const POWER_GENERATOR: String = "generator"
const POWER_BYPASS: String = "bypass"

@export var zesa_controller_path: NodePath = NodePath("")
@export var feeder_indicator_light_path: NodePath = NodePath("")
@export var genset_beacon_light_path: NodePath = NodePath("")
@export var emergency_backup_light_paths: Array[NodePath] = []
@export var auto_register_district: bool = true

var _zesa: Node = null
var _feeder_light: OmniLight3D = null
var _genset_beacon: OmniLight3D = null
var _emergency_lights: Array[Light3D] = []

var _power_source: String = POWER_GRID
var _blind_spot_active: bool = false
var _blind_spot_remaining_s: float = 0.0
var _diesel_contaminated: bool = false
var _standalone_blackout_remaining_s: float = 0.0
var _standalone_in_ats: bool = false
var _standalone_in_extended: bool = false


func _ready() -> void:
	add_to_group(&"zesa_power_consumer")
	add_to_group(&"zesa_listener")
	add_to_group(&"zesa_grid_controllers")
	add_to_group(&"loc10_zesa_bridge")
	_cache_nodes()
	_bind_zesa_controller()
	_sync_initial_state()


func _physics_process(delta: float) -> void:
	if _zesa == null and delta > 0.0:
		_advance_standalone_timers(delta)


func bind_zesa_controller(controller: Node) -> void:
	if controller == null:
		return
	_zesa = controller
	_register_and_connect_zesa()
	_sync_initial_state()


func trigger_zesa_load_shed(duration_seconds: float = 60.0) -> void:
	var safe_dur: float = maxf(ATS_BLIND_SPOT_S, duration_seconds)
	if _zesa != null and _zesa.has_method("trigger_zesa_blackout"):
		_zesa.call("trigger_zesa_blackout", DISTRICT_MOUNT_PLEASANT, safe_dur, "loc10_load_shed")
		return
	# Standalone fallback mirroring exact SYS-02 12.0 s ATS blind spot + 90.0 s diesel sabotage
	_power_source = POWER_NONE
	_blind_spot_active = true
	_blind_spot_remaining_s = ATS_BLIND_SPOT_S
	_standalone_blackout_remaining_s = safe_dur
	_standalone_in_ats = true
	_standalone_in_extended = false
	_apply_power_visuals_and_broadcast(false, _power_source, true)
	ats_switchover_state_changed.emit("ats_switchover_blind_spot", true, ATS_BLIND_SPOT_S)


func restore_zesa_grid() -> void:
	if _zesa != null and _zesa.has_method("clear_blackout"):
		if _zesa.has_method("refuel_genset"):
			_zesa.call("refuel_genset", GENSET_MEGACHURCH_ID)
		_zesa.call("clear_blackout", DISTRICT_MOUNT_PLEASANT)
		return
	_diesel_contaminated = false
	_power_source = POWER_GRID
	_blind_spot_active = false
	_blind_spot_remaining_s = 0.0
	_standalone_blackout_remaining_s = 0.0
	_standalone_in_ats = false
	_standalone_in_extended = false
	_apply_power_visuals_and_broadcast(true, _power_source, false)
	ats_switchover_state_changed.emit("grid_restored", false, 0.0)


func sabotage_genset_diesel(contaminated: bool = true) -> void:
	_diesel_contaminated = contaminated
	if _zesa != null and _zesa.has_method("sabotage_diesel"):
		_zesa.call("sabotage_diesel", GENSET_MEGACHURCH_ID, contaminated)


func set_district_power(district_id: String, powered: bool) -> void:
	if not district_id.is_empty() and district_id != DISTRICT_MOUNT_PLEASANT and district_id != "all":
		return
	var src: String = POWER_GRID if powered else POWER_NONE
	if _zesa != null and _zesa.has_method("get_power_source"):
		src = str(_zesa.call("get_power_source", DISTRICT_MOUNT_PLEASANT))
	_power_source = src
	_blind_spot_active = (not powered) or (src == POWER_NONE)
	_apply_power_visuals_and_broadcast(powered, src, _blind_spot_active)


func on_zesa_blackout(is_blackout: bool) -> void:
	if is_blackout:
		trigger_zesa_load_shed(60.0)
	else:
		restore_zesa_grid()


func is_powered() -> bool:
	return _power_source != POWER_NONE


func is_ats_blind_spot_active() -> bool:
	if _zesa != null and _zesa.has_method("is_electronic_security_blind"):
		return bool(_zesa.call("is_electronic_security_blind", DISTRICT_MOUNT_PLEASANT))
	return _blind_spot_active or _power_source == POWER_NONE


func get_power_source() -> String:
	return _power_source


func get_power_snapshot() -> Dictionary:
	var rem: float = _blind_spot_remaining_s
	if _zesa != null and _zesa.has_method("get_blind_spot_remaining"):
		rem = float(_zesa.call("get_blind_spot_remaining", DISTRICT_MOUNT_PLEASANT))
	return {
		"district_id": DISTRICT_MOUNT_PLEASANT,
		"genset_id": GENSET_MEGACHURCH_ID,
		"powered": is_powered(),
		"power_source": _power_source,
		"blind_spot_active": is_ats_blind_spot_active(),
		"blind_spot_remaining_s": rem,
		"diesel_contaminated": _diesel_contaminated,
		"ats_window_s": ATS_BLIND_SPOT_S,
		"contaminated_diesel_window_s": CONTAMINATED_DIESEL_S,
	}


func _cache_nodes() -> void:
	_feeder_light = get_node_or_null(feeder_indicator_light_path) as OmniLight3D
	_genset_beacon = get_node_or_null(genset_beacon_light_path) as OmniLight3D
	_emergency_lights.clear()
	for p: NodePath in emergency_backup_light_paths:
		var lamp: Light3D = get_node_or_null(p) as Light3D
		if lamp != null:
			_emergency_lights.append(lamp)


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
	if _zesa == null:
		return
	if auto_register_district and _zesa.has_method("has_district") and not bool(_zesa.call("has_district", DISTRICT_MOUNT_PLEASANT)):
		var schedule: Array = [[6.0, 8.5], [18.5, 22.0]]
		var genset_cfg: Dictionary = {
			"id": GENSET_MEGACHURCH_ID,
			"capacity_kva": 350.0,
			"diesel_contaminated": _diesel_contaminated,
		}
		_zesa.call("register_district", DISTRICT_MOUNT_PLEASANT, schedule, genset_cfg)
	if _zesa.has_signal("district_power_changed") and not _zesa.is_connected("district_power_changed", Callable(self, "_on_district_power_changed")):
		_zesa.connect("district_power_changed", Callable(self, "_on_district_power_changed"))
	if _zesa.has_signal("switchover_started") and not _zesa.is_connected("switchover_started", Callable(self, "_on_switchover_started")):
		_zesa.connect("switchover_started", Callable(self, "_on_switchover_started"))
	if _zesa.has_signal("generator_online") and not _zesa.is_connected("generator_online", Callable(self, "_on_generator_online")):
		_zesa.connect("generator_online", Callable(self, "_on_generator_online"))
	if _zesa.has_signal("generator_failed") and not _zesa.is_connected("generator_failed", Callable(self, "_on_generator_failed")):
		_zesa.connect("generator_failed", Callable(self, "_on_generator_failed"))
	if _zesa.has_signal("blind_spot_changed") and not _zesa.is_connected("blind_spot_changed", Callable(self, "_on_blind_spot_changed")):
		_zesa.connect("blind_spot_changed", Callable(self, "_on_blind_spot_changed"))


func _sync_initial_state() -> void:
	if _zesa != null and _zesa.has_method("get_power_source"):
		_power_source = str(_zesa.call("get_power_source", DISTRICT_MOUNT_PLEASANT))
		_blind_spot_active = bool(_zesa.call("is_electronic_security_blind", DISTRICT_MOUNT_PLEASANT))
	_apply_power_visuals_and_broadcast(is_powered(), _power_source, _blind_spot_active)


func _advance_standalone_timers(delta: float) -> void:
	if _standalone_in_ats:
		_blind_spot_remaining_s = maxf(0.0, _blind_spot_remaining_s - delta)
		if _blind_spot_remaining_s <= 0.0:
			_standalone_in_ats = false
			if _diesel_contaminated:
				_standalone_in_extended = true
				_blind_spot_active = true
				_blind_spot_remaining_s = CONTAMINATED_DIESEL_S
				_power_source = POWER_NONE
				_apply_power_visuals_and_broadcast(false, _power_source, true)
				ats_switchover_state_changed.emit("diesel_contaminated_blackout", true, CONTAMINATED_DIESEL_S)
			else:
				_blind_spot_active = false
				_power_source = POWER_GENERATOR
				_apply_power_visuals_and_broadcast(true, _power_source, false)
				ats_switchover_state_changed.emit("genset_online", false, 0.0)
	elif _standalone_in_extended:
		_blind_spot_remaining_s = maxf(0.0, _blind_spot_remaining_s - delta)
		if _blind_spot_remaining_s <= 0.0:
			_standalone_in_extended = false
			_blind_spot_active = false
			_power_source = POWER_BYPASS
			_apply_power_visuals_and_broadcast(true, _power_source, false)
			ats_switchover_state_changed.emit("utility_bypass_restored", false, 0.0)


func _on_district_power_changed(district_id: String, powered: bool, source: String) -> void:
	if district_id != DISTRICT_MOUNT_PLEASANT:
		return
	_power_source = source
	_blind_spot_active = not powered
	_apply_power_visuals_and_broadcast(powered, source, _blind_spot_active)


func _on_switchover_started(district_id: String, _genset_id: String, blind_spot_s: float) -> void:
	if district_id != DISTRICT_MOUNT_PLEASANT:
		return
	_blind_spot_active = true
	_blind_spot_remaining_s = blind_spot_s
	_power_source = POWER_NONE
	_apply_power_visuals_and_broadcast(false, _power_source, true)
	ats_switchover_state_changed.emit("ats_switchover_blind_spot", true, blind_spot_s)


func _on_generator_online(district_id: String, _genset_id: String) -> void:
	if district_id != DISTRICT_MOUNT_PLEASANT:
		return
	_blind_spot_active = false
	_blind_spot_remaining_s = 0.0
	_power_source = POWER_GENERATOR
	_apply_power_visuals_and_broadcast(true, _power_source, false)
	ats_switchover_state_changed.emit("genset_online", false, 0.0)


func _on_generator_failed(district_id: String, _genset_id: String, _reason: String) -> void:
	if district_id != DISTRICT_MOUNT_PLEASANT:
		return
	_blind_spot_active = true
	_blind_spot_remaining_s = CONTAMINATED_DIESEL_S
	_diesel_contaminated = true
	_power_source = POWER_NONE
	_apply_power_visuals_and_broadcast(false, _power_source, true)
	ats_switchover_state_changed.emit("diesel_contaminated_blackout", true, CONTAMINATED_DIESEL_S)


func _on_blind_spot_changed(district_id: String, active: bool) -> void:
	if district_id != DISTRICT_MOUNT_PLEASANT:
		return
	_blind_spot_active = active
	_apply_power_visuals_and_broadcast(is_powered(), _power_source, active)


func _apply_power_visuals_and_broadcast(powered: bool, source: String, blind_spot: bool) -> void:
	if _feeder_light != null:
		_feeder_light.light_color = Color(0.22, 0.95, 0.45, 1.0) if source == POWER_GRID else Color(0.98, 0.22, 0.14, 1.0)
		_feeder_light.light_energy = 1.1 if powered else 0.35
	if _genset_beacon != null:
		_genset_beacon.visible = (source == POWER_GENERATOR) or blind_spot
		_genset_beacon.light_color = Color(1.0, 0.72, 0.22, 1.0) if source == POWER_GENERATOR else Color(1.0, 0.16, 0.12, 1.0)
		_genset_beacon.light_energy = 1.6 if source == POWER_GENERATOR else (2.0 if blind_spot else 0.0)

	var emergency_on: bool = (not powered) or blind_spot
	for lamp: Light3D in _emergency_lights:
		if is_instance_valid(lamp):
			lamp.visible = emergency_on

	var tree: SceneTree = get_tree()
	if tree != null:
		for n: Node in tree.get_nodes_in_group(&"mount_pleasant_zesa_lights"):
			if n is Light3D and not n.is_in_group(&"zesa_backup_power"):
				(n as Light3D).visible = powered
		for n: Node in tree.get_nodes_in_group(&"zesa_backup_power"):
			if n is Light3D:
				(n as Light3D).visible = emergency_on
		for n: Node in tree.get_nodes_in_group(&"loc10_choir_acoustic_mask"):
			if n.has_method("set_zesa_blackout"):
				n.call("set_zesa_blackout", not powered)
		for n: Node in tree.get_nodes_in_group(&"loc10_av_vault_controller"):
			if n.has_method("set_zesa_blackout"):
				n.call("set_zesa_blackout", not powered)

	megachurch_power_changed.emit(powered, source, blind_spot)
