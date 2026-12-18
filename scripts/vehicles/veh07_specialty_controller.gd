class_name Veh07SpecialtyController
extends Node3D
## Strict-typed Godot 4.3 Forward+ specialty vehicle controller for VEH-07
## (No Way Home — Harare, Zimbabwe).
## Supports:
##   - PEUGEOT_504: Mdhara Chibwe's 1978 Peugeot 504 saloon (RHD, bench seats)
##   - ARMORED_VAN: Syndicate M23 bullion carrier (ballistic armor, vault lock, strobes)
##   - CARGO_FORKLIFT: M10 RGM Airport cargo forklift (hydraulic mast lift, rear-steer)
##   - CHIVERO_BOAT: M16 Lake Chivero fiberglass outboard motorboat (buoyancy, rudder, prop)

enum VehicleKind {
	PEUGEOT_504,
	ARMORED_VAN,
	CARGO_FORKLIFT,
	CHIVERO_BOAT,
}

signal vault_breached(vehicle_id: String)
signal fork_height_changed(new_height_m: float)
signal armor_damaged(remaining_hp: float, max_hp: float)
signal headlamp_toggled(enabled: bool)
signal strobe_toggled(enabled: bool)

@export var vehicle_id: String = "veh07_peugeot_504"
@export var vehicle_kind: VehicleKind = VehicleKind.PEUGEOT_504
@export var mission_tag: String = "HARARE_FREEROAM"
@export var is_right_hand_drive: bool = true
@export var max_speed_mps: float = 38.0
@export var acceleration_mps2: float = 7.5
@export var brake_decel_mps2: float = 16.0
@export var max_steer_rad: float = 0.52
@export var passenger_capacity: int = 5

# Armored Van (M23) parameters
@export var armor_max_hp: float = 1200.0
@export var ballistic_reduction: float = 0.75
@export var vault_locked: bool = true
@export var strobes_active: bool = false

# Cargo Forklift (M10) parameters
@export var fork_min_height_m: float = 0.04
@export var fork_max_height_m: float = 2.10
@export var fork_lift_speed_mps: float = 0.65

# Lake Chivero Boat (M16) parameters
@export var water_level_y: float = 0.0
@export var buoyancy_stiffness: float = 6.5
@export var water_drag: float = 1.45
@export var max_rudder_rad: float = 0.60

var current_speed_mps: float = 0.0
var current_steer_rad: float = 0.0
var armor_hp: float = 1200.0
var fork_height_m: float = 0.04
var headlamps_enabled: bool = false
var carried_pallet_id: String = ""
var prop_spin_rad: float = 0.0
var _strobe_timer: float = 0.0
var _buoyancy_phase: float = 0.0

@onready var _visual_root: Node3D = get_node_or_null("VisualRoot") as Node3D


func _ready() -> void:
	armor_hp = armor_max_hp
	fork_height_m = clampf(fork_height_m, fork_min_height_m, fork_max_height_m)
	_apply_kind_defaults()


func _apply_kind_defaults() -> void:
	match vehicle_kind:
		VehicleKind.PEUGEOT_504:
			is_right_hand_drive = true
			passenger_capacity = 5
		VehicleKind.ARMORED_VAN:
			is_right_hand_drive = true
			passenger_capacity = 4
		VehicleKind.CARGO_FORKLIFT:
			is_right_hand_drive = false
			passenger_capacity = 1
		VehicleKind.CHIVERO_BOAT:
			is_right_hand_drive = true # Starboard helm console
			passenger_capacity = 5


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	match vehicle_kind:
		VehicleKind.PEUGEOT_504:
			_step_ground_vehicle(delta, false)
		VehicleKind.ARMORED_VAN:
			_step_ground_vehicle(delta, false)
			_step_strobes(delta)
		VehicleKind.CARGO_FORKLIFT:
			_step_ground_vehicle(delta, true)
		VehicleKind.CHIVERO_BOAT:
			_step_watercraft(delta)


func step_control(throttle: float, steer: float, brake: float, delta: float) -> void:
	var clamped_throttle: float = clampf(throttle, -1.0, 1.0)
	var clamped_steer: float = clampf(steer, -1.0, 1.0)
	var clamped_brake: float = clampf(brake, 0.0, 1.0)

	if clamped_brake > 0.05:
		current_speed_mps = move_toward(current_speed_mps, 0.0, brake_decel_mps2 * clamped_brake * delta)
	elif absf(clamped_throttle) > 0.01:
		var target_speed: float = clamped_throttle * max_speed_mps
		if clamped_throttle < 0.0:
			target_speed *= 0.42
		current_speed_mps = move_toward(current_speed_mps, target_speed, acceleration_mps2 * delta)
	else:
		var coast_drag: float = water_drag if vehicle_kind == VehicleKind.CHIVERO_BOAT else 3.2
		current_speed_mps = move_toward(current_speed_mps, 0.0, coast_drag * delta)

	var steer_limit: float = max_rudder_rad if vehicle_kind == VehicleKind.CHIVERO_BOAT else max_steer_rad
	current_steer_rad = lerpf(current_steer_rad, clamped_steer * steer_limit, clampf(delta * 8.0, 0.0, 1.0))


func _step_ground_vehicle(delta: float, rear_wheel_steer: bool) -> void:
	if absf(current_speed_mps) > 0.02:
		var steer_sign: float = -1.0 if rear_wheel_steer else 1.0
		var yaw_rate: float = (current_speed_mps / 3.2) * tan(current_steer_rad) * steer_sign
		rotate_y(yaw_rate * delta)
		var forward_vec: Vector3 = -global_transform.basis.z
		global_position += forward_vec * current_speed_mps * delta


func _step_watercraft(delta: float) -> void:
	_buoyancy_phase += delta * 2.1
	var bob_offset: float = sin(_buoyancy_phase) * 0.035
	var target_y: float = water_level_y + bob_offset
	global_position.y = lerpf(global_position.y, target_y, clampf(buoyancy_stiffness * delta, 0.0, 1.0))

	if absf(current_speed_mps) > 0.02:
		var turn_rate: float = current_steer_rad * clampf(absf(current_speed_mps) / 6.0, 0.25, 1.35)
		rotate_y(-turn_rate * delta)
		var forward_vec: Vector3 = -global_transform.basis.z
		global_position += forward_vec * current_speed_mps * delta
		prop_spin_rad = fmod(prop_spin_rad + absf(current_speed_mps) * 14.0 * delta, TAU)


func _step_strobes(delta: float) -> void:
	if not strobes_active:
		return
	_strobe_timer += delta


func set_headlamps(enabled: bool) -> void:
	headlamps_enabled = enabled
	headlamp_toggled.emit(headlamps_enabled)


func set_strobes(enabled: bool) -> void:
	if vehicle_kind != VehicleKind.ARMORED_VAN:
		return
	strobes_active = enabled
	strobe_toggled.emit(strobes_active)


func apply_ballistic_damage(raw_damage: float) -> float:
	if raw_damage <= 0.0:
		return armor_hp
	var effective_damage: float = raw_damage
	if vehicle_kind == VehicleKind.ARMORED_VAN:
		effective_damage = raw_damage * (1.0 - clampf(ballistic_reduction, 0.0, 0.95))
	armor_hp = maxf(0.0, armor_hp - effective_damage)
	armor_damaged.emit(armor_hp, armor_max_hp)
	return armor_hp


func breach_vault() -> bool:
	if vehicle_kind != VehicleKind.ARMORED_VAN:
		return false
	if not vault_locked:
		return true
	vault_locked = false
	vault_breached.emit(vehicle_id)
	return true


func set_fork_height(target_height_m: float) -> float:
	if vehicle_kind != VehicleKind.CARGO_FORKLIFT:
		return fork_height_m
	var clamped: float = clampf(target_height_m, fork_min_height_m, fork_max_height_m)
	if not is_equal_approx(clamped, fork_height_m):
		fork_height_m = clamped
		fork_height_changed.emit(fork_height_m)
	return fork_height_m


func lift_forks(direction: float, delta: float) -> float:
	if vehicle_kind != VehicleKind.CARGO_FORKLIFT:
		return fork_height_m
	return set_fork_height(fork_height_m + clampf(direction, -1.0, 1.0) * fork_lift_speed_mps * delta)


func attach_cargo_pallet(pallet_id: String) -> bool:
	if vehicle_kind != VehicleKind.CARGO_FORKLIFT or not carried_pallet_id.is_empty():
		return false
	if pallet_id.strip_edges().is_empty():
		return false
	carried_pallet_id = pallet_id
	return true


func detach_cargo_pallet() -> String:
	var released: String = carried_pallet_id
	carried_pallet_id = ""
	return released


func get_visual_root() -> Node3D:
	return _visual_root
