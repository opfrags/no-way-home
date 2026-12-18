# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Zone:    LOC-10 (ZoneRoot_MountPleasant — Mount Pleasant Megachurch Complex)
# File:    res://scripts/world/mount_pleasant_loc10/choir_bass_acoustic_mask_controller.gd
# Role:    94.0 dB Choir Bass Acoustic Masking Controller for M08, M28, S03_01-03.
#          Masks player footsteps, vault lockpicking, and low-speed thermal drilling
#          during worship choir bass crescendos; drops PA power during ZESA blackouts.
# ==============================================================================
class_name ChoirBassAcousticMaskController
extends Node3D

signal masking_window_changed(active: bool, spl_db: float)
signal choir_phase_changed(phase_name: String, spl_db: float)
signal action_masked_evaluation(action_name: String, masked: bool, action_db: float, mask_spl_db: float)

enum ChoirPhase {
	QUIET_INTERVAL,
	WORSHIP_AMBIENT,
	CHOIR_CRESCENDO_94DB,
	ZESA_BLACKOUT_ACOUSTIC,
}

const PEAK_CHOIR_BASS_DB: float = 94.0
const AMBIENT_WORSHIP_DB: float = 68.0
const QUIET_INTERVAL_DB: float = 46.0
const BLACKOUT_ACOUSTIC_DB: float = 52.0
const MASKING_THRESHOLD_DB: float = 82.0
const MASKING_EFFECTIVE_RADIUS_M: float = 44.0
const FALLOFF_DB_PER_METER_OUTSIDE: float = 0.65

@export var service_active: bool = true
@export var auto_cycle: bool = true
@export var crescendo_cycle_sec: float = 24.0
@export var crescendo_window_sec: float = 9.5
@export var stage_origin_path: NodePath = NodePath("")
@export var stage_light_paths: Array[NodePath] = []

var _phase: ChoirPhase = ChoirPhase.WORSHIP_AMBIENT
var _cycle_time_s: float = 0.0
var _current_spl_db: float = AMBIENT_WORSHIP_DB
var _zesa_blackout: bool = false
var _manual_crescendo_remaining_s: float = 0.0
var _was_masking_open: bool = false
var _stage_origin: Node3D = null
var _stage_lights: Array[Light3D] = []


func _ready() -> void:
	add_to_group(&"loc10_choir_acoustic_mask")
	add_to_group(&"zesa_listener")
	_cache_nodes()
	_evaluate_phase(true)


func _physics_process(delta: float) -> void:
	advance_acoustic_cycle(delta)


func advance_acoustic_cycle(delta: float) -> void:
	if delta <= 0.0:
		return
	if _manual_crescendo_remaining_s > 0.0:
		_manual_crescendo_remaining_s = maxf(0.0, _manual_crescendo_remaining_s - delta)
	elif auto_cycle and service_active and not _zesa_blackout:
		var safe_cycle: float = maxf(4.0, crescendo_cycle_sec)
		_cycle_time_s = fposmod(_cycle_time_s + delta, safe_cycle)
	_evaluate_phase(false)


func trigger_crescendo_now(duration_s: float = 9.5) -> void:
	if _zesa_blackout or not service_active:
		return
	_manual_crescendo_remaining_s = maxf(0.5, duration_s)
	_evaluate_phase(false)


func set_service_active(active: bool) -> void:
	service_active = active
	if not service_active:
		_manual_crescendo_remaining_s = 0.0
	_evaluate_phase(false)


func set_zesa_blackout(is_blackout: bool) -> void:
	if _zesa_blackout == is_blackout:
		return
	_zesa_blackout = is_blackout
	if _zesa_blackout:
		_manual_crescendo_remaining_s = 0.0
	_evaluate_phase(true)


func on_zesa_blackout(is_blackout: bool) -> void:
	set_zesa_blackout(is_blackout)


func get_current_spl_db() -> float:
	return _current_spl_db


func get_phase() -> ChoirPhase:
	return _phase


func get_phase_name() -> String:
	match _phase:
		ChoirPhase.QUIET_INTERVAL:
			return "QUIET_INTERVAL"
		ChoirPhase.WORSHIP_AMBIENT:
			return "WORSHIP_AMBIENT"
		ChoirPhase.CHOIR_CRESCENDO_94DB:
			return "CHOIR_CRESCENDO_94DB"
		ChoirPhase.ZESA_BLACKOUT_ACOUSTIC:
			return "ZESA_BLACKOUT_ACOUSTIC"
	return "UNKNOWN"


func is_masking_window_open() -> bool:
	return (not _zesa_blackout) and _current_spl_db >= MASKING_THRESHOLD_DB


func get_masking_budget_db(world_pos: Vector3 = Vector3.ZERO, use_world_pos: bool = false) -> float:
	if not use_world_pos:
		return _current_spl_db
	var origin: Vector3 = _stage_origin.global_position if _stage_origin != null else global_position
	var dist: float = origin.distance_to(world_pos)
	if dist <= MASKING_EFFECTIVE_RADIUS_M:
		return _current_spl_db
	var excess: float = dist - MASKING_EFFECTIVE_RADIUS_M
	return maxf(QUIET_INTERVAL_DB, _current_spl_db - excess * FALLOFF_DB_PER_METER_OUTSIDE)


func is_action_masked(
	action_db: float,
	world_pos: Vector3 = Vector3.ZERO,
	use_world_pos: bool = false,
	action_name: String = "stealth_action"
) -> bool:
	var local_mask_db: float = get_masking_budget_db(world_pos, use_world_pos)
	var masked: bool = (not _zesa_blackout) and (local_mask_db >= action_db)
	action_masked_evaluation.emit(action_name, masked, action_db, local_mask_db)
	return masked


func get_acoustic_snapshot() -> Dictionary:
	return {
		"phase": get_phase_name(),
		"current_spl_db": _current_spl_db,
		"peak_spl_db": PEAK_CHOIR_BASS_DB,
		"masking_window_open": is_masking_window_open(),
		"zesa_blackout": _zesa_blackout,
		"service_active": service_active,
		"cycle_time_s": _cycle_time_s,
	}


func _cache_nodes() -> void:
	if not stage_origin_path.is_empty():
		_stage_origin = get_node_or_null(stage_origin_path) as Node3D
	_stage_lights.clear()
	for p: NodePath in stage_light_paths:
		var light_node: Light3D = get_node_or_null(p) as Light3D
		if light_node != null:
			_stage_lights.append(light_node)


func _evaluate_phase(force_emit: bool) -> void:
	var prev_phase: ChoirPhase = _phase
	var safe_cycle: float = maxf(4.0, crescendo_cycle_sec)
	var safe_window: float = clampf(crescendo_window_sec, 1.0, safe_cycle - 1.0)

	if _zesa_blackout:
		_phase = ChoirPhase.ZESA_BLACKOUT_ACOUSTIC
		_current_spl_db = BLACKOUT_ACOUSTIC_DB
	elif not service_active:
		_phase = ChoirPhase.QUIET_INTERVAL
		_current_spl_db = QUIET_INTERVAL_DB
	elif _manual_crescendo_remaining_s > 0.0:
		_phase = ChoirPhase.CHOIR_CRESCENDO_94DB
		_current_spl_db = PEAK_CHOIR_BASS_DB
	else:
		var crescendo_start: float = safe_cycle - safe_window
		if _cycle_time_s >= crescendo_start:
			_phase = ChoirPhase.CHOIR_CRESCENDO_94DB
			var t: float = (_cycle_time_s - crescendo_start) / safe_window
			var envelope: float = sin(clampf(t, 0.0, 1.0) * PI)
			# Plateau cleanly at 94.0 dB during the heart of the choir bass crescendo
			_current_spl_db = PEAK_CHOIR_BASS_DB if (t >= 0.15 and t <= 0.85) else lerpf(AMBIENT_WORSHIP_DB, PEAK_CHOIR_BASS_DB, clampf(envelope * 1.4, 0.0, 1.0))
		elif _cycle_time_s < 4.0:
			_phase = ChoirPhase.QUIET_INTERVAL
			_current_spl_db = QUIET_INTERVAL_DB
		else:
			_phase = ChoirPhase.WORSHIP_AMBIENT
			_current_spl_db = AMBIENT_WORSHIP_DB

	var now_open: bool = is_masking_window_open()
	if force_emit or _phase != prev_phase:
		choir_phase_changed.emit(get_phase_name(), _current_spl_db)
	if force_emit or now_open != _was_masking_open:
		_was_masking_open = now_open
		masking_window_changed.emit(now_open, _current_spl_db)

	_update_stage_lights()


func _update_stage_lights() -> void:
	for light_node: Light3D in _stage_lights:
		if not is_instance_valid(light_node):
			continue
		if _zesa_blackout:
			light_node.visible = false
		else:
			light_node.visible = true
			light_node.light_energy = 4.2 if _phase == ChoirPhase.CHOIR_CRESCENDO_94DB else 2.6
