# ==============================================================================
# File: scripts/world/cbd_loc01/joina_city_interiors.gd
# Project: No Way Home — Harare Open-World (Godot 4.3 Forward+)
# Task: LOC-01 | Sub-Agent: LOC01-A03 | Date: 2026-12-17
# Scope: Joina City service lifts (L0/L2/Rooftop), 2nd-floor glass booth access
#        & M01 alarm state, and ZESA 12.0s emergency lighting transition.
# ==============================================================================
class_name JoinaCityInteriors
extends Node3D

signal lift_arrived(floor_id: StringName, elevation_m: float)
signal glass_booth_access_changed(unlocked: bool)
signal glass_booth_alarm_triggered(reason: String)

const FLOOR_ELEVATIONS: Dictionary = {
	&"L0_GROUND": 0.0,
	&"L2_GLASS_BOOTH": 10.0,
	&"ROOFTOP": 96.0,
}

@export var lift_cab_path: NodePath = NodePath("ServiceLiftCab")
@export var emergency_lights_root_path: NodePath = NodePath("ZesaEmergencyLights")
@export var lift_speed_mps: float = 8.0

var _current_floor: StringName = &"L0_GROUND"
var _target_elevation: float = 0.0
var _is_moving: bool = false
var _booth_unlocked: bool = false
var _booth_alarm_active: bool = false


func _physics_process(delta: float) -> void:
	if not _is_moving:
		return
	var cab: Node3D = get_node_or_null(lift_cab_path) as Node3D
	if cab == null:
		_is_moving = false
		return
	var next_y: float = move_toward(cab.position.y, _target_elevation, lift_speed_mps * delta)
	cab.position.y = next_y
	if is_equal_approx(next_y, _target_elevation):
		_is_moving = false
		lift_arrived.emit(_current_floor, _target_elevation)


func call_service_lift(floor_id: StringName) -> bool:
	if not FLOOR_ELEVATIONS.has(floor_id):
		return false
	_current_floor = floor_id
	_target_elevation = float(FLOOR_ELEVATIONS[floor_id])
	_is_moving = true
	return true


func set_glass_booth_unlocked(unlocked: bool) -> void:
	_booth_unlocked = unlocked
	glass_booth_access_changed.emit(_booth_unlocked)


func trigger_glass_booth_alarm(reason: String = "forced_entry") -> void:
	if _booth_alarm_active:
		return
	_booth_alarm_active = true
	glass_booth_alarm_triggered.emit(reason)


func set_zesa_state(is_powered: bool, _load_shedding_stage: int = 0) -> void:
	var root: Node = get_node_or_null(emergency_lights_root_path)
	if root == null:
		return
	for child: Node in root.get_children():
		if child is Light3D:
			(child as Light3D).visible = not is_powered
