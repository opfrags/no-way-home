extends VehicleBody3D
class_name HarareVehicle
## =============================================================================
## No Way Home — HarareVehicle (SYS-01)
## Arcade-realistic Godot 4.3 vehicle controller supporting solo driving and
## 2-player local co-op (driver + passenger seat for Munashe / Tariro / Gary).
## =============================================================================

signal occupant_entered(actor: Node, seat: String)
signal occupant_exited(actor: Node, seat: String)

@export var vehicle_display_name: String = "Harare Kombi"
@export var max_engine_force: float = 2800.0
@export var max_brake_force: float = 95.0
@export var max_steer_angle: float = 0.48
@export var top_speed_kmh: float = 115.0

var driver: Node3D = null
var passenger: Node3D = null
var headlights_on: bool = false

func _physics_process(delta: float) -> void:
	if driver == null:
		engine_force = 0.0
		brake = 18.0
		steering = move_toward(steering, 0.0, delta * 3.0)
		return

	var throttle := Input.get_axis("move_back", "move_forward")
	var steer := Input.get_axis("move_right", "move_left")
	var handbrake := Input.is_action_pressed("jump")
	var speed_kmh := linear_velocity.length() * 3.6

	steering = move_toward(steering, steer * max_steer_angle, delta * 4.5)
	if speed_kmh < top_speed_kmh:
		engine_force = throttle * max_engine_force
	else:
		engine_force = 0.0
	brake = max_brake_force if handbrake else (0.0 if absf(throttle) > 0.05 else 8.0)

func enter_vehicle(actor: Node3D) -> String:
	if actor == null:
		return ""
	if driver == null:
		driver = actor
		occupant_entered.emit(actor, "driver")
		return "driver"
	if passenger == null:
		passenger = actor
		occupant_entered.emit(actor, "passenger")
		return "passenger"
	return ""

func exit_vehicle(actor: Node3D) -> Vector3:
	var seat := ""
	if actor == driver:
		driver = null
		seat = "driver"
	elif actor == passenger:
		passenger = null
		seat = "passenger"
	if seat != "":
		occupant_exited.emit(actor, seat)
	var offset := Vector3(-2.1, 0.4, 0.0) if seat == "driver" else Vector3(2.1, 0.4, 0.0)
	return global_position + global_transform.basis * offset
