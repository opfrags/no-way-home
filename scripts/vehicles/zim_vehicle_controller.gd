extends VehicleBody3D
## =============================================================================
## No Way Home — ZimVehicleController (Harare driving physics)
## -----------------------------------------------------------------------------
## Arcade-but-weighted VehicleBody3D tuned for kombis, Fits and bakkies: slow
## steering ramp, handbrake that cuts rear grip for rank manoeuvres, engine cut
## whenever nobody is in the driver's seat.
##
## Required node hierarchy (scenes/vehicles/test_kombi.tscn):
##   Kombi (VehicleBody3D, THIS SCRIPT)  collision_mask = world|vehicle (5)
##   ├── Chassis (CollisionShape3D)
##   ├── PedestrianSensor (Area3D, vehicle_pedestrian_sensor.gd)
##   ├── WheelFL / WheelFR (VehicleWheel3D, use_as_steering)
##   ├── WheelRL / WheelRR (VehicleWheel3D, use_as_traction) -> rear_* exports
##   ├── DriverSeat (Area3D, vehicle_seat.gd)
##   └── ExitMarker (Marker3D)
##
## Exported parameters: steering/power/brake/grip + the two rear wheels.
##
## Input contract: active_driver_prefix is set by PlayerController.enter_vehicle
## to "p1_" or "p2_", which is why two players can each drive their own car in
## local co-op. Leaving it empty falls back to the engine's ui_* actions so the
## scene can still be test-driven on its own in the editor.
##
## COLLISION RULE: never add the player layer (2) to this body's mask. Godot
## 4.3 wheel raycasts share the body mask, and a wheel ray hitting a pedestrian
## capsule launches the car (reproduced: 70 m/s on driver exit). Pedestrians are
## handled by PedestrianSensor instead.
##
## Extension notes for other agents:
##   - Swap the blockout chassis for an approved .glb from VEHICLES_MANIFEST.md
##     and keep the four wheel nodes at the real axle positions.
##   - Traffic AI should drive `steering`/`engine_force` directly and set
##     is_occupied = true, bypassing input entirely.
## =============================================================================

class_name ZimVehicleController

@export var active_driver_prefix: String = "p1_" # "p1_"/"p2_" when driven, "" = ui_* fallback
@export var is_occupied: bool = false

@export var max_steer: float = 0.45
@export var steer_speed: float = 5.0
@export var engine_power: float = 3000.0
@export var brake_power: float = 12.0
@export var handbrake_friction: float = 0.8
@export var normal_rear_friction: float = 3.0

## NodePaths, not node-typed exports: Godot 4.3 does not resolve the latter in
## hand-authored .tscn files, which silently disabled the handbrake before.
@export var rear_left_wheel_path: NodePath
@export var rear_right_wheel_path: NodePath

var rear_left_wheel: VehicleWheel3D = null
var rear_right_wheel: VehicleWheel3D = null


func _ready() -> void:
	rear_left_wheel = get_node_or_null(rear_left_wheel_path) as VehicleWheel3D
	rear_right_wheel = get_node_or_null(rear_right_wheel_path) as VehicleWheel3D
	if rear_left_wheel == null or rear_right_wheel == null:
		push_warning("%s: rear wheel paths unset — handbrake slide disabled." % name)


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
			# Negative: this project's forward is -Z (Godot/glTF convention, and
			# the same heading the on-foot controller uses), while Godot's raw
			# positive engine_force pushes a VehicleBody3D along +Z.
			engine_force = -accel_input * engine_power
			brake = 0.0
		else:
			engine_force = 0.0
			brake = 1.5

func _set_rear_friction(value: float) -> void:
	if rear_left_wheel:
		rear_left_wheel.wheel_friction_slip = value
	if rear_right_wheel:
		rear_right_wheel.wheel_friction_slip = value
