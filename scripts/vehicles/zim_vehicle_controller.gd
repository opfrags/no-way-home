extends VehicleBody3D
class_name ZimVehicleController

@export var active_driver_prefix: String = "" # Leave empty for solo/P1 (ui_*), or set e.g. "p2_" for local co-op
@export var is_occupied: bool = true

@export var max_steer: float = 0.45
@export var steer_speed: float = 5.0
@export var engine_power: float = 350.0
@export var brake_power: float = 12.0
@export var handbrake_friction: float = 0.8
@export var normal_rear_friction: float = 3.0

@export var rear_left_wheel: VehicleWheel3D
@export var rear_right_wheel: VehicleWheel3D

func _physics_process(delta: float) -> void:
	if not is_occupied:
		engine_force = 0.0
		brake = brake_power * 0.5
		return

	var left_act := (active_driver_prefix + "left") if active_driver_prefix != "" else "ui_left"
	var right_act := (active_driver_prefix + "right") if active_driver_prefix != "" else "ui_right"
	var up_act := (active_driver_prefix + "up") if active_driver_prefix != "" else "ui_up"
	var down_act := (active_driver_prefix + "down") if active_driver_prefix != "" else "ui_down"
	var hb_act := (active_driver_prefix + "handbrake") if active_driver_prefix != "" else "ui_accept"

	var steer_input := Input.get_axis(right_act, left_act)
	var accel_input := Input.get_axis(down_act, up_act)
	var handbrake := Input.is_action_pressed(hb_act)

	steering = move_toward(steering, steer_input * max_steer, steer_speed * delta)

	if handbrake:
		engine_force = 0.0
		brake = brake_power * 0.6
		_set_rear_friction(handbrake_friction)
	else:
		_set_rear_friction(normal_rear_friction)
		if accel_input != 0.0:
			engine_force = accel_input * engine_power
			brake = 0.0
		else:
			engine_force = 0.0
			brake = 1.5

func _set_rear_friction(value: float) -> void:
	if rear_left_wheel:
		rear_left_wheel.wheel_friction_slip = value
	if rear_right_wheel:
		rear_right_wheel.wheel_friction_slip = value
