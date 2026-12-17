# ==============================================================================
# File: scripts/world/cbd_loc01/zesa_cbd_grid_controller.gd
# Project: No Way Home (Harare Open-World, Godot 4.3)
# Task: LOC-01 — ZESA Load-Shedding & Exact 12-Second Diesel Generator Switchover
# Author: Sub-Agent LOC01-A08 | Branch: agent/gemini/LOC-01 | Date: 2026-12-17
# ==============================================================================
class_name ZesaCbdGridController
extends Node3D

enum CbdPowerState {
	GRID_NORMAL,
	ZESA_BLACKOUT,
	GENSET_BACKUP,
}

signal zesa_cut_started()
signal genset_switchover_countdown(seconds_left: float)
signal genset_online(genset_id: String)
signal genset_sabotaged(genset_id: String)
signal power_state_changed(new_state: CbdPowerState, previous_state: CbdPowerState)
signal zesa_grid_restored()

const GENSET_SWITCHOVER_SECONDS: float = 12.0
const GROUP_STREETLIGHTS: StringName = &"harare_streetlights"
const GROUP_EMERGENCY_CIRCUITS: StringName = &"cbd_emergency_circuits"
const GROUP_BLACKOUT_AUX_LIGHTS: StringName = &"cbd_blackout_aux_lights"
const GROUP_ZESA_CONTROLLERS: StringName = &"zesa_grid_controllers"

@export_group("Scene NodePaths")
@export var genset_unit_paths: Array[NodePath] = []
@export var day_night_cycle_path: NodePath = NodePath("")
@export var world_environment_path: NodePath = NodePath("")

@export_group("Switchover & Lighting Tuning")
@export_range(0.0, 1.0, 0.05) var countdown_emit_interval: float = 0.1
@export var emergency_circuit_tint: Color = Color(1.0, 0.72, 0.34, 1.0)
@export_range(0.1, 3.0, 0.05) var emergency_circuit_energy_scale: float = 0.85
@export_range(0.0, 1.0, 0.01) var blackout_ambient_multiplier: float = 0.12
@export_range(0.0, 1.0, 0.01) var backup_ambient_multiplier: float = 0.45

var _power_state: CbdPowerState = CbdPowerState.GRID_NORMAL
var _gensets: Array[ZesaGensetUnit] = []
var _gensets_by_id: Dictionary = {}
var _switchover_remaining: float = 0.0
var _countdown_emit_accum: float = 0.0
var _cut_duration_remaining: float = 0.0
var _auto_restore_enabled: bool = false
var _flicker_clock: float = 0.0
var _base_ambient_energy: float = 1.0
var _has_cached_ambient: bool = false


func _ready() -> void:
	add_to_group(GROUP_ZESA_CONTROLLERS)
	_cache_world_environment_baseline()
	_register_gensets()
	_apply_state_visuals(CbdPowerState.GRID_NORMAL, 0.0)


func _physics_process(delta: float) -> void:
	if _power_state == CbdPowerState.ZESA_BLACKOUT:
		_process_blackout_window(delta)
	elif _power_state == CbdPowerState.GENSET_BACKUP:
		_process_auto_restore(delta)


func trigger_zesa_load_shed(duration_seconds: float = 0.0) -> void:
	if _power_state != CbdPowerState.GRID_NORMAL:
		return
	_switchover_remaining = GENSET_SWITCHOVER_SECONDS
	_countdown_emit_accum = 0.0
	_flicker_clock = 0.0
	_auto_restore_enabled = duration_seconds > 0.0
	_cut_duration_remaining = maxf(0.0, duration_seconds)
	_transition_state(CbdPowerState.ZESA_BLACKOUT)
	zesa_cut_started.emit()
	genset_switchover_countdown.emit(_switchover_remaining)
	for unit: ZesaGensetUnit in _gensets:
		unit.begin_ats_countdown(GENSET_SWITCHOVER_SECONDS)


func restore_zesa_grid() -> void:
	if _power_state == CbdPowerState.GRID_NORMAL:
		return
	_switchover_remaining = 0.0
	_countdown_emit_accum = 0.0
	_cut_duration_remaining = 0.0
	_auto_restore_enabled = false
	for unit: ZesaGensetUnit in _gensets:
		unit.notify_grid_restored()
	_transition_state(CbdPowerState.GRID_NORMAL)
	zesa_grid_restored.emit()


func sabotage_genset(
	genset_id: String,
	method: ZesaGensetUnit.SabotageMethod = ZesaGensetUnit.SabotageMethod.CUT_FUEL_LINE,
	actor_id: String = "tendai"
) -> bool:
	if not _gensets_by_id.has(genset_id):
		return false
	var unit: ZesaGensetUnit = _gensets_by_id[genset_id] as ZesaGensetUnit
	if unit == null:
		return false
	if method == ZesaGensetUnit.SabotageMethod.CUT_FUEL_LINE:
		return unit.cut_fuel_line(actor_id)
	return unit.trip_ats_breaker(actor_id)


func get_power_state() -> CbdPowerState:
	return _power_state


func get_switchover_seconds_remaining() -> float:
	return _switchover_remaining


func is_stealth_blind_spot_active() -> bool:
	return _power_state == CbdPowerState.ZESA_BLACKOUT


func get_online_genset_ids() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for unit: ZesaGensetUnit in _gensets:
		if unit.is_running():
			ids.append(unit.genset_id)
	return ids


func _process_blackout_window(delta: float) -> void:
	_flicker_clock += delta
	_notify_blackout_aux_lights(true, _compute_inverter_flicker(_flicker_clock))
	if _switchover_remaining > 0.0:
		_switchover_remaining = maxf(0.0, _switchover_remaining - delta)
		_countdown_emit_accum += delta
		if _switchover_remaining == 0.0 or _countdown_emit_accum >= countdown_emit_interval:
			_countdown_emit_accum = 0.0
			genset_switchover_countdown.emit(_switchover_remaining)
		if _switchover_remaining == 0.0:
			_complete_ats_switchover()
	_process_auto_restore(delta)


func _process_auto_restore(delta: float) -> void:
	if not _auto_restore_enabled:
		return
	_cut_duration_remaining = maxf(0.0, _cut_duration_remaining - delta)
	if _cut_duration_remaining == 0.0:
		restore_zesa_grid()


func _complete_ats_switchover() -> void:
	var online_count: int = 0
	for unit: ZesaGensetUnit in _gensets:
		if unit.attempt_ats_transfer():
			online_count += 1
	if online_count > 0:
		_transition_state(CbdPowerState.GENSET_BACKUP)


func _transition_state(new_state: CbdPowerState) -> void:
	if new_state == _power_state:
		return
	var prev: CbdPowerState = _power_state
	_power_state = new_state
	_apply_state_visuals(new_state, _compute_inverter_flicker(_flicker_clock))
	power_state_changed.emit(new_state, prev)


func _apply_state_visuals(state: CbdPowerState, flicker_intensity: float) -> void:
	match state:
		CbdPowerState.GRID_NORMAL:
			_notify_streetlights(true)
			_notify_emergency_circuits(false)
			_notify_blackout_aux_lights(false, 0.0)
			_apply_environment_ambient_scale(1.0)
		CbdPowerState.ZESA_BLACKOUT:
			_notify_streetlights(false)
			_notify_emergency_circuits(false)
			_notify_blackout_aux_lights(true, flicker_intensity)
			_apply_environment_ambient_scale(blackout_ambient_multiplier)
		CbdPowerState.GENSET_BACKUP:
			_notify_streetlights(false)
			_notify_emergency_circuits(true)
			_notify_blackout_aux_lights(false, 0.0)
			_apply_environment_ambient_scale(backup_ambient_multiplier)


func _register_gensets() -> void:
	_gensets.clear()
	_gensets_by_id.clear()
	if genset_unit_paths.is_empty():
		_discover_child_gensets(self)
	else:
		for path: NodePath in genset_unit_paths:
			var unit: ZesaGensetUnit = get_node_or_null(path) as ZesaGensetUnit
			if unit != null:
				_bind_genset_unit(unit)


func _discover_child_gensets(root: Node) -> void:
	for child: Node in root.get_children():
		var unit: ZesaGensetUnit = child as ZesaGensetUnit
		if unit != null:
			_bind_genset_unit(unit)
		else:
			_discover_child_gensets(child)


func _bind_genset_unit(unit: ZesaGensetUnit) -> void:
	if _gensets.has(unit):
		return
	_gensets.append(unit)
	_gensets_by_id[unit.genset_id] = unit
	if not unit.unit_online.is_connected(_on_unit_online):
		unit.unit_online.connect(_on_unit_online)
	if not unit.unit_sabotaged.is_connected(_on_unit_sabotaged):
		unit.unit_sabotaged.connect(_on_unit_sabotaged)
	if not unit.unit_offline.is_connected(_on_unit_offline):
		unit.unit_offline.connect(_on_unit_offline)


func _on_unit_online(genset_id: String) -> void:
	genset_online.emit(genset_id)
	if _power_state == CbdPowerState.ZESA_BLACKOUT and _switchover_remaining <= 0.0:
		_transition_state(CbdPowerState.GENSET_BACKUP)


func _on_unit_sabotaged(genset_id: String, _method: ZesaGensetUnit.SabotageMethod) -> void:
	genset_sabotaged.emit(genset_id)
	if _power_state == CbdPowerState.GENSET_BACKUP and get_online_genset_ids().is_empty():
		_transition_state(CbdPowerState.ZESA_BLACKOUT)


func _on_unit_offline(_genset_id: String) -> void:
	if _power_state == CbdPowerState.GENSET_BACKUP and get_online_genset_ids().is_empty():
		_transition_state(CbdPowerState.ZESA_BLACKOUT)


func _notify_streetlights(powered: bool) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group(GROUP_STREETLIGHTS):
		if node.has_method("set_grid_powered"):
			node.call("set_grid_powered", powered)


func _notify_emergency_circuits(active: bool) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group(GROUP_EMERGENCY_CIRCUITS):
		if node.has_method("set_emergency_circuit_active"):
			node.call("set_emergency_circuit_active", active, emergency_circuit_tint, emergency_circuit_energy_scale)


func _notify_blackout_aux_lights(active: bool, flicker_intensity: float) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group(GROUP_BLACKOUT_AUX_LIGHTS):
		if node.has_method("set_blackout_aux_active"):
			node.call("set_blackout_aux_active", active, flicker_intensity)


func _cache_world_environment_baseline() -> void:
	if world_environment_path.is_empty():
		return
	var env_node: WorldEnvironment = get_node_or_null(world_environment_path) as WorldEnvironment
	if env_node != null and env_node.environment != null:
		_base_ambient_energy = env_node.environment.ambient_light_energy
		_has_cached_ambient = true


func _apply_environment_ambient_scale(multiplier: float) -> void:
	if not _has_cached_ambient or world_environment_path.is_empty():
		return
	var env_node: WorldEnvironment = get_node_or_null(world_environment_path) as WorldEnvironment
	if env_node != null and env_node.environment != null:
		env_node.environment.ambient_light_energy = _base_ambient_energy * multiplier


func _compute_inverter_flicker(elapsed: float) -> float:
	if elapsed < 2.5:
		var pulse: float = 0.5 + 0.5 * sin(elapsed * 29.0) * cos(elapsed * 13.0)
		return clampf(0.35 + 0.65 * pulse, 0.2, 1.0)
	return 0.85 + 0.15 * sin(elapsed * 4.5)
