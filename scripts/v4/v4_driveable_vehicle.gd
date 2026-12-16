class_name V4DriveableVehicle
extends CharacterBody3D
## =============================================================================
## No Way Home (V4) — Driveable Harare Vehicles
## -----------------------------------------------------------------------------
## Arcade-realistic driveable vehicle controller supporting:
##   - Harare Kombi          (harare_kombi.glb)
##   - Mushikashika Sedan    (mushikashika_sedan.glb)
##   - ZRP Patrol Van        (zrp_patrol_van.glb)
##
## Features:
##   - Press F near any vehicle to enter; press F again to exit cleanly onto
##     the sidewalk (Zimbabwe LHT kerb-side priority with clearance raycast).
##   - WASD drive/steer with vehicle-specific torque, top speed, and grip.
##   - Space handbrake drift with lateral slip, boosted yaw, and body roll.
##   - H procedural kombi/sedan/ZRP horn (AudioStreamGenerator, zero ext audio).
##   - Working headlights & taillights automatically synced to Harare night
##     lighting (plus manual L toggle), brake-light brightening, and ZRP
##     alternating red/blue roof beacons.
##   - 4-corner terrain-following wheel suspension with slope alignment,
##     accel squat, brake dive, cornering roll, and wheel spin/steer.
##   - Collision-avoiding chase camera (SpringArm3D) with speed FOV kick.
## =============================================================================

signal driver_entered(driver: Node3D)
signal driver_exited(driver: Node3D)
signal horn_honked(vehicle_kind: String)
signal headlights_toggled(enabled: bool)
signal drift_state_changed(is_drifting: bool)

const VEHICLE_ASSET_DIRS: Array[String] = [
	"res://assets/vehicles",
	"res://assets/blender/vehicles",
]

const WORLD_COLLISION_MASK: int = 1
const GRAVITY: float = 24.0

# Exact dimensions, lighting anchors, seat positions (Zimbabwe RHD = -X side),
# and arcade handling profiles for all three Harare vehicle GLBs (+Z forward).
const VEHICLE_CONFIGS: Dictionary = {
	"harare_kombi": {
		"display_name": "Harare Kombi",
		"file": "harare_kombi.glb",
		"y_offset": 0.004,
		"box_size": Vector3(1.88, 1.98, 4.95),
		"box_center_y": 1.04,
		"wheelbase_half": 1.58,
		"track_half": 0.84,
		"driver_seat": Vector3(-0.46, 0.82, 1.05),
		"exit_offset_x": 1.72,
		"max_speed": 22.0,
		"max_reverse": 8.0,
		"accel": 11.5,
		"brake_decel": 22.0,
		"coast_decel": 4.2,
		"steer_rate": 2.15,
		"grip_normal": 8.2,
		"grip_drift": 2.1,
		"roll_factor": 0.085,
		"pitch_factor": 0.032,
		"cam_distance": 7.6,
		"cam_height": 2.85,
		"headlight_l": Vector3(-0.63, 0.93, 2.51),
		"headlight_r": Vector3(0.63, 0.93, 2.51),
		"spot_pos": Vector3(0.0, 0.96, 2.54),
		"taillight_l": Vector3(-0.72, 0.86, -2.38),
		"taillight_r": Vector3(0.72, 0.86, -2.38),
		"has_beacon": false,
		"horn_freq_a": 370.0,
		"horn_freq_b": 466.0,
	},
	"mushikashika_sedan": {
		"display_name": "Mushikashika Sedan",
		"file": "mushikashika_sedan.glb",
		"y_offset": 0.004,
		"box_size": Vector3(1.76, 1.46, 4.42),
		"box_center_y": 0.78,
		"wheelbase_half": 1.38,
		"track_half": 0.78,
		"driver_seat": Vector3(-0.40, 0.56, 0.28),
		"exit_offset_x": 1.62,
		"max_speed": 26.5,
		"max_reverse": 9.5,
		"accel": 14.8,
		"brake_decel": 25.0,
		"coast_decel": 3.8,
		"steer_rate": 2.55,
		"grip_normal": 9.4,
		"grip_drift": 1.85,
		"roll_factor": 0.065,
		"pitch_factor": 0.028,
		"cam_distance": 6.4,
		"cam_height": 2.25,
		"headlight_l": Vector3(-0.58, 0.72, 2.22),
		"headlight_r": Vector3(0.58, 0.72, 2.22),
		"spot_pos": Vector3(0.0, 0.76, 2.25),
		"taillight_l": Vector3(-0.64, 0.84, -2.08),
		"taillight_r": Vector3(0.64, 0.84, -2.08),
		"has_beacon": false,
		"horn_freq_a": 415.0,
		"horn_freq_b": 523.0,
	},
	"zrp_patrol_van": {
		"display_name": "ZRP Patrol Van",
		"file": "zrp_patrol_van.glb",
		"y_offset": 0.024,
		"box_size": Vector3(1.96, 2.15, 5.28),
		"box_center_y": 1.12,
		"wheelbase_half": 1.72,
		"track_half": 0.88,
		"driver_seat": Vector3(-0.48, 0.90, 0.85),
		"exit_offset_x": 1.80,
		"max_speed": 23.5,
		"max_reverse": 8.5,
		"accel": 12.6,
		"brake_decel": 23.0,
		"coast_decel": 4.4,
		"steer_rate": 2.05,
		"grip_normal": 8.6,
		"grip_drift": 2.2,
		"roll_factor": 0.078,
		"pitch_factor": 0.030,
		"cam_distance": 8.0,
		"cam_height": 3.05,
		"headlight_l": Vector3(-0.65, 1.02, 2.68),
		"headlight_r": Vector3(0.65, 1.02, 2.68),
		"spot_pos": Vector3(0.0, 1.04, 2.71),
		"taillight_l": Vector3(-0.78, 0.96, -2.55),
		"taillight_r": Vector3(0.78, 0.96, -2.55),
		"has_beacon": true,
		"beacon_y": 2.86,
		"beacon_z": 0.35,
		"horn_freq_a": 540.0,
		"horn_freq_b": 720.0,
	},
}

@export_enum("harare_kombi", "mushikashika_sedan", "zrp_patrol_van") var vehicle_kind: String = "harare_kombi"
@export var auto_load_visual: bool = true
@export var interact_radius: float = 4.6
@export var chase_base_fov: float = 74.0
@export var chase_max_fov: float = 88.0
@export var mouse_orbit_sensitivity: float = 0.0024

var _cfg: Dictionary = {}
var _chassis_pivot: Node3D = null
var _visual_root: Node3D = null
var _driver_seat: Marker3D = null
var _collision_shape: CollisionShape3D = null

# Chase camera rig
var _chase_rig: Node3D = null
var _chase_spring: SpringArm3D = null
var _chase_camera: Camera3D = null
var _cam_yaw_offset: float = 0.0
var _cam_pitch: float = -0.22
var _cam_orbit_idle_timer: float = 0.0

# Lighting & ZRP beacon nodes
var _headlight_spot_l: SpotLight3D = null
var _headlight_spot_r: SpotLight3D = null
var _headlight_mesh_l: MeshInstance3D = null
var _headlight_mesh_r: MeshInstance3D = null
var _taillight_mesh_l: MeshInstance3D = null
var _taillight_mesh_r: MeshInstance3D = null
var _taillight_mat: StandardMaterial3D = null
var _beacon_red_light: OmniLight3D = null
var _beacon_blue_light: OmniLight3D = null
var _beacon_red_mat: StandardMaterial3D = null
var _beacon_blue_mat: StandardMaterial3D = null
var _headlights_on: bool = false
var _manual_headlight_override: int = -1  # -1 = auto (follow night), 0 = off, 1 = on
var _beacon_active: bool = false
var _beacon_phase: float = 0.0
var _lighting_check_timer: float = 0.0

# Wheel discovery (optional spin/steer if wheel sub-meshes exist in GLB)
var _front_wheels: Array[Node3D] = []
var _rear_wheels: Array[Node3D] = []
var _wheel_spin_angle: float = 0.0

# Procedural horn audio
var _horn_player: AudioStreamPlayer3D = null
var _horn_playback: AudioStreamGeneratorPlayback = null
var _horn_phase_a: float = 0.0
var _horn_phase_b: float = 0.0
var _horn_active: bool = false
var _horn_pulse_timer: float = 0.0

# Driving state
var _driver: Node3D = null
var _forward_speed: float = 0.0
var _lateral_speed: float = 0.0
var _steer_input: float = 0.0
var _smoothed_steer: float = 0.0
var _is_braking: bool = false
var _is_drifting: bool = false
var _susp_pitch: float = 0.0
var _susp_roll: float = 0.0
var _susp_y_offset: float = 0.0
var _terrain_normal: Vector3 = Vector3.UP
var _horn_was_down: bool = false
var _light_key_was_down: bool = false
var _exit_cooldown: float = 0.0


# -----------------------------------------------------------------------------
# Static Factory Helpers
# -----------------------------------------------------------------------------
static func spawn_vehicle(kind: String, world_pos: Vector3, yaw_rad: float = 0.0) -> V4DriveableVehicle:
	var script_res: GDScript = load("res://scripts/v4/v4_driveable_vehicle.gd") as GDScript
	var vehicle: V4DriveableVehicle
	if script_res != null:
		vehicle = script_res.new() as V4DriveableVehicle
	else:
		vehicle = V4DriveableVehicle.new()
	vehicle.vehicle_kind = kind if VEHICLE_CONFIGS.has(kind) else "harare_kombi"
	vehicle.name = "%s_%d" % [vehicle.vehicle_kind, randi() % 10000]
	vehicle.position = world_pos
	vehicle.rotation.y = yaw_rad
	return vehicle


## Upgrades an already-spawned static/traffic GLB vehicle into a driveable one.
static func wrap_existing_vehicle(existing_visual: Node3D, kind: String) -> V4DriveableVehicle:
	if existing_visual == null:
		return null
	var parent_node: Node = existing_visual.get_parent()
	var xform: Transform3D = existing_visual.global_transform
	var vehicle := V4DriveableVehicle.new()
	vehicle.vehicle_kind = kind if VEHICLE_CONFIGS.has(kind) else "harare_kombi"
	vehicle.auto_load_visual = false
	vehicle.name = "%s_Driveable" % existing_visual.name
	if parent_node != null:
		parent_node.add_child(vehicle)
		vehicle.global_transform = xform
		existing_visual.reparent(vehicle._chassis_pivot, false)
		existing_visual.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, float(vehicle._cfg.get("y_offset", 0.0)), 0.0))
		vehicle._visual_root = existing_visual
		vehicle._discover_wheels(existing_visual)
	return vehicle


func _ready() -> void:
	add_to_group("driveable_vehicles")
	_cfg = VEHICLE_CONFIGS.get(vehicle_kind, VEHICLE_CONFIGS["harare_kombi"])

	collision_layer = 4
	collision_mask = WORLD_COLLISION_MASK | 4
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(42.0)
	floor_stop_on_slope = false

	_build_collision_body()
	_build_chassis_and_seat()
	if auto_load_visual and _visual_root == null:
		_load_vehicle_glb()
	_build_lights_and_beacons()
	_build_chase_camera()
	_build_horn_audio()
	_sync_night_headlights(true)


# -----------------------------------------------------------------------------
# Public API (Called by V4PlayerController & HUD)
# -----------------------------------------------------------------------------
func get_display_name() -> String:
	return String(_cfg.get("display_name", "Harare Vehicle"))


func get_vehicle_kind() -> String:
	return vehicle_kind


func get_interact_radius() -> float:
	return interact_radius


func get_interaction_prompt() -> String:
	return "Press F to drive %s" % get_display_name()


func is_occupied() -> bool:
	return is_instance_valid(_driver)


func get_driver() -> Node3D:
	return _driver


func get_steer_input() -> float:
	return _smoothed_steer


func get_speed_mps() -> float:
	return absf(_forward_speed)


func get_speed_kmh() -> float:
	return absf(_forward_speed) * 3.6


func is_drifting() -> bool:
	return _is_drifting


func are_headlights_on() -> bool:
	return _headlights_on


func get_driver_seat_global_transform() -> Transform3D:
	if is_instance_valid(_driver_seat):
		return _driver_seat.global_transform
	return global_transform


func get_chase_camera() -> Camera3D:
	return _chase_camera


func set_headlights_enabled(enabled: bool, manual: bool = true) -> void:
	if manual:
		_manual_headlight_override = 1 if enabled else 0
	if _headlights_on == enabled:
		return
	_headlights_on = enabled
	_apply_headlight_visuals()
	headlights_toggled.emit(_headlights_on)


func honk_horn(duration_sec: float = 0.42) -> void:
	_horn_pulse_timer = maxf(_horn_pulse_timer, duration_sec)
	if bool(_cfg.get("has_beacon", false)):
		_beacon_active = not _beacon_active
	horn_honked.emit(vehicle_kind)


func enter_driver(driver: Node3D) -> bool:
	if driver == null or is_instance_valid(_driver):
		return false
	_driver = driver
	_exit_cooldown = 0.25
	_cam_yaw_offset = 0.0
	_cam_pitch = -0.20

	if is_instance_valid(_chase_spring):
		_chase_spring.add_excluded_object(get_rid())
		if driver is CollisionObject3D:
			_chase_spring.add_excluded_object((driver as CollisionObject3D).get_rid())
	if is_instance_valid(_chase_camera):
		_chase_camera.current = true

	_sync_night_headlights(true)
	driver_entered.emit(driver)
	return true


## Exits the driver cleanly onto an unobstructed sidewalk spot and returns it.
func exit_driver() -> Vector3:
	var prev_driver: Node3D = _driver
	var exit_pos: Vector3 = compute_safe_sidewalk_exit_position()
	_driver = null
	_steer_input = 0.0
	_is_drifting = false
	_horn_active = false
	_horn_pulse_timer = 0.0
	if is_instance_valid(_chase_camera):
		_chase_camera.current = false
	if prev_driver != null:
		driver_exited.emit(prev_driver)
	return exit_pos


## Computes a safe sidewalk exit position (Zimbabwe LHT: left kerb side first,
## then right side, then behind the vehicle) with ground-height raycast snap.
func compute_safe_sidewalk_exit_position() -> Vector3:
	var side_dist: float = float(_cfg.get("exit_offset_x", 1.75))
	var right_vec: Vector3 = global_transform.basis.x.normalized()
	var forward_vec: Vector3 = global_transform.basis.z.normalized()

	# In +Z forward coordinates, +X is the vehicle's left side (kerb/sidewalk in LHT).
	var candidates: Array[Vector3] = [
		global_position + right_vec * side_dist,
		global_position - right_vec * side_dist,
		global_position - forward_vec * (float(_cfg.get("wheelbase_half", 1.6)) + 1.6),
		global_position + right_vec * (side_dist + 1.1),
	]

	var world_3d: World3D = get_world_3d()
	if world_3d == null or world_3d.direct_space_state == null:
		return candidates[0]

	var space: PhysicsDirectSpaceState3D = world_3d.direct_space_state
	var exclude_rids: Array[RID] = [get_rid()]
	if is_instance_valid(_driver) and _driver is CollisionObject3D:
		exclude_rids.append((_driver as CollisionObject3D).get_rid())

	for candidate: Vector3 in candidates:
		# Check horizontal clearance from vehicle center to candidate
		var from_clear: Vector3 = global_position + Vector3(0.0, 0.9, 0.0)
		var to_clear: Vector3 = candidate + Vector3(0.0, 0.9, 0.0)
		var clear_q := PhysicsRayQueryParameters3D.create(from_clear, to_clear, WORLD_COLLISION_MASK)
		clear_q.exclude = exclude_rids
		if not space.intersect_ray(clear_q).is_empty():
			continue

		# Snap candidate cleanly to sidewalk/road surface
		var ground_q := PhysicsRayQueryParameters3D.create(
			candidate + Vector3(0.0, 2.5, 0.0),
			candidate + Vector3(0.0, -4.0, 0.0),
			WORLD_COLLISION_MASK
		)
		ground_q.exclude = exclude_rids
		var hit: Dictionary = space.intersect_ray(ground_q)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit.get("position", candidate)
			return Vector3(hit_pos.x, hit_pos.y + 0.06, hit_pos.z)
		return candidate

	return candidates[0]


# -----------------------------------------------------------------------------
# Input (Mouse Orbit for Chase Camera)
# -----------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(_driver):
		return
	if event is InputEventMouseMotion:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			var motion: InputEventMouseMotion = event as InputEventMouseMotion
			_cam_yaw_offset -= motion.relative.x * mouse_orbit_sensitivity
			_cam_pitch = clampf(
				_cam_pitch - motion.relative.y * mouse_orbit_sensitivity,
				deg_to_rad(-42.0),
				deg_to_rad(18.0)
			)
			_cam_orbit_idle_timer = 1.6


# -----------------------------------------------------------------------------
# Physics & Arcade Vehicle Simulation
# -----------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if _exit_cooldown > 0.0:
		_exit_cooldown = maxf(0.0, _exit_cooldown - delta)

	var throttle: float = 0.0
	var steer_raw: float = 0.0
	var handbrake: bool = false
	var horn_down: bool = false
	var light_down: bool = false

	if is_instance_valid(_driver):
		throttle = float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) \
			- float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
		steer_raw = float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)) \
			- float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
		handbrake = Input.is_physical_key_pressed(KEY_SPACE)
		horn_down = Input.is_physical_key_pressed(KEY_H)
		light_down = Input.is_physical_key_pressed(KEY_L)

		if horn_down and not _horn_was_down:
			honk_horn(0.35)
		_horn_was_down = horn_down
		_horn_active = horn_down or _horn_pulse_timer > 0.0

		if light_down and not _light_key_was_down:
			set_headlights_enabled(not _headlights_on, true)
		_light_key_was_down = light_down
	else:
		_horn_was_down = false
		_light_key_was_down = false
		_horn_active = _horn_pulse_timer > 0.0

	if _horn_pulse_timer > 0.0:
		_horn_pulse_timer = maxf(0.0, _horn_pulse_timer - delta)

	_steer_input = steer_raw
	_smoothed_steer = lerpf(_smoothed_steer, _steer_input, clampf(delta * 9.5, 0.0, 1.0))

	var max_speed: float = float(_cfg.get("max_speed", 22.0))
	var max_reverse: float = float(_cfg.get("max_reverse", 8.0))
	var accel_rate: float = float(_cfg.get("accel", 12.0))
	var brake_decel: float = float(_cfg.get("brake_decel", 22.0))
	var coast_decel: float = float(_cfg.get("coast_decel", 4.0))
	var steer_rate: float = float(_cfg.get("steer_rate", 2.15))

	var prev_forward: float = _forward_speed
	_is_braking = false

	# Longitudinal acceleration / braking / coasting
	if is_instance_valid(_driver):
		if handbrake:
			_is_braking = true
			var hb_drag: float = brake_decel * (0.48 if absf(_smoothed_steer) > 0.15 else 1.15)
			_forward_speed = move_toward(_forward_speed, 0.0, hb_drag * delta)
		elif throttle > 0.01:
			if _forward_speed < -0.35:
				_is_braking = true
				_forward_speed = move_toward(_forward_speed, 0.0, brake_decel * delta)
			else:
				_forward_speed = move_toward(_forward_speed, max_speed, accel_rate * throttle * delta)
		elif throttle < -0.01:
			if _forward_speed > 0.35:
				_is_braking = true
				_forward_speed = move_toward(_forward_speed, 0.0, brake_decel * delta)
			else:
				_forward_speed = move_toward(_forward_speed, -max_reverse, accel_rate * 0.72 * absf(throttle) * delta)
		else:
			_forward_speed = move_toward(_forward_speed, 0.0, coast_decel * delta)
	else:
		# Parked brake when unoccupied
		_forward_speed = move_toward(_forward_speed, 0.0, brake_decel * 0.9 * delta)

	# Steering & Handbrake Drift
	var speed_abs: float = absf(_forward_speed)
	var drift_now: bool = is_instance_valid(_driver) and handbrake and speed_abs > 5.0 and absf(_smoothed_steer) > 0.15
	if drift_now != _is_drifting:
		_is_drifting = drift_now
		drift_state_changed.emit(_is_drifting)

	if speed_abs > 0.25:
		var steer_dir: float = 1.0 if _forward_speed >= 0.0 else -1.0
		var speed_factor: float = clampf(speed_abs / 5.5, 0.15, 1.0)
		var high_speed_damp: float = lerpf(1.0, 0.58, clampf(speed_abs / max_speed, 0.0, 1.0))
		var drift_yaw_boost: float = 1.48 if _is_drifting else 1.0
		var yaw_delta: float = _smoothed_steer * steer_rate * speed_factor * high_speed_damp * drift_yaw_boost * steer_dir * delta
		rotation.y += yaw_delta

		# Induce controllable lateral drift slip when handbraking in a turn
		if _is_drifting:
			_lateral_speed = lerpf(_lateral_speed, -_smoothed_steer * speed_abs * 0.44, clampf(delta * 4.5, 0.0, 1.0))
		else:
			var grip: float = float(_cfg.get("grip_normal", 8.5))
			_lateral_speed = move_toward(_lateral_speed, 0.0, grip * delta * maxf(1.0, speed_abs * 0.35))
	else:
		_lateral_speed = move_toward(_lateral_speed, 0.0, 12.0 * delta)

	# Compose world velocity (+Z forward, +X left in vehicle local space)
	var forward_dir: Vector3 = global_transform.basis.z
	forward_dir.y = 0.0
	forward_dir = forward_dir.normalized() if forward_dir.length_squared() > 0.0001 else Vector3.BACK
	var right_dir: Vector3 = global_transform.basis.x
	right_dir.y = 0.0
	right_dir = right_dir.normalized() if right_dir.length_squared() > 0.0001 else Vector3.RIGHT

	var horiz_vel: Vector3 = forward_dir * _forward_speed + right_dir * _lateral_speed
	velocity.x = horiz_vel.x
	velocity.z = horiz_vel.z
	if is_on_floor():
		velocity.y = minf(velocity.y, 0.0)
	else:
		velocity.y -= GRAVITY * delta

	move_and_slide()

	# Damp speed cleanly on wall/curb collisions
	var actual_horiz := Vector3(velocity.x, 0.0, velocity.z)
	_forward_speed = actual_horiz.dot(forward_dir)
	_lateral_speed = actual_horiz.dot(right_dir)

	# 4-Corner Terrain-Following Suspension & Dynamic Chassis Pitch/Roll
	var long_accel: float = (_forward_speed - prev_forward) / maxf(delta, 0.001)
	_update_suspension_and_wheels(delta, long_accel)
	_update_brake_and_beacon_lights(delta)
	_update_horn_audio()


func _process(delta: float) -> void:
	# Periodic check against Harare lighting for automatic night headlights
	_lighting_check_timer -= delta
	if _lighting_check_timer <= 0.0:
		_lighting_check_timer = 1.0
		_sync_night_headlights(false)

	# Smooth Chase Camera
	if is_instance_valid(_chase_rig):
		var cam_h: float = float(_cfg.get("cam_height", 2.6))
		var target_pos: Vector3 = global_position + Vector3(0.0, cam_h, 0.0)
		_chase_rig.global_position = _chase_rig.global_position.lerp(target_pos, clampf(delta * 14.0, 0.0, 1.0))

		if _cam_orbit_idle_timer > 0.0:
			_cam_orbit_idle_timer = maxf(0.0, _cam_orbit_idle_timer - delta)
		elif absf(_forward_speed) > 1.0:
			# Gently recenter chase camera behind vehicle while driving
			_cam_yaw_offset = lerp_angle(_cam_yaw_offset, 0.0, clampf(delta * 3.2, 0.0, 1.0))

		# Camera looks toward +Z (vehicle forward) so SpringArm extends to -Z (behind)
		var target_yaw: float = rotation.y + PI + _cam_yaw_offset
		var cur_yaw: float = _chase_rig.rotation.y
		_chase_rig.rotation = Vector3(
			_cam_pitch,
			lerp_angle(cur_yaw, target_yaw, clampf(delta * 8.5, 0.0, 1.0)),
			0.0
		)

	if is_instance_valid(_chase_camera):
		var max_speed: float = maxf(float(_cfg.get("max_speed", 22.0)), 1.0)
		var speed_t: float = clampf(absf(_forward_speed) / max_speed, 0.0, 1.0)
		var target_fov: float = lerpf(chase_base_fov, chase_max_fov, speed_t)
		if _is_drifting:
			target_fov += 2.5
		_chase_camera.fov = lerpf(_chase_camera.fov, target_fov, clampf(delta * 6.0, 0.0, 1.0))


# -----------------------------------------------------------------------------
# 4-Corner Terrain-Following Suspension & Wheel Animation
# -----------------------------------------------------------------------------
func _update_suspension_and_wheels(delta: float, long_accel: float) -> void:
	if not is_instance_valid(_chassis_pivot):
		return

	var wb: float = float(_cfg.get("wheelbase_half", 1.55))
	var tr: float = float(_cfg.get("track_half", 0.82))
	var corners: Array[Vector3] = [
		Vector3(tr, 0.0, wb),    # FL
		Vector3(-tr, 0.0, wb),   # FR
		Vector3(tr, 0.0, -wb),   # RL
		Vector3(-tr, 0.0, -wb),  # RR
	]

	var world_3d: World3D = get_world_3d()
	var sampled_heights: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var normal_accum: Vector3 = Vector3.ZERO
	var hit_count: int = 0

	if world_3d != null and world_3d.direct_space_state != null:
		var space: PhysicsDirectSpaceState3D = world_3d.direct_space_state
		for i: int in range(4):
			var world_corner: Vector3 = global_transform * corners[i]
			var q := PhysicsRayQueryParameters3D.create(
				world_corner + Vector3(0.0, 1.2, 0.0),
				world_corner + Vector3(0.0, -1.4, 0.0),
				WORLD_COLLISION_MASK
			)
			q.exclude = [get_rid()]
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				var hp: Vector3 = hit.get("position", world_corner)
				sampled_heights[i] = hp.y - global_position.y
				normal_accum += (hit.get("normal", Vector3.UP) as Vector3)
				hit_count += 1

	var terrain_pitch: float = 0.0
	var terrain_roll: float = 0.0
	var terrain_y: float = 0.0
	if hit_count >= 2:
		_terrain_normal = (normal_accum / float(hit_count)).normalized()
		var front_avg: float = (sampled_heights[0] + sampled_heights[1]) * 0.5
		var rear_avg: float = (sampled_heights[2] + sampled_heights[3]) * 0.5
		var left_avg: float = (sampled_heights[0] + sampled_heights[2]) * 0.5
		var right_avg: float = (sampled_heights[1] + sampled_heights[3]) * 0.5
		terrain_pitch = clampf(atan2(rear_avg - front_avg, wb * 2.0), -0.38, 0.38)
		terrain_roll = clampf(atan2(left_avg - right_avg, tr * 2.0), -0.32, 0.32)
		terrain_y = clampf((front_avg + rear_avg) * 0.5, -0.18, 0.18)

	# Dynamic squat / nose-dive / cornering roll
	var pitch_k: float = float(_cfg.get("pitch_factor", 0.03))
	var roll_k: float = float(_cfg.get("roll_factor", 0.075))
	var dynamic_pitch: float = clampf(-long_accel * pitch_k * 0.08, -0.075, 0.085)
	var speed_ratio: float = clampf(absf(_forward_speed) / maxf(float(_cfg.get("max_speed", 22.0)), 1.0), 0.0, 1.0)
	var dynamic_roll: float = _smoothed_steer * speed_ratio * roll_k * (1.55 if _is_drifting else 1.0)

	var blend: float = clampf(delta * 10.0, 0.0, 1.0)
	_susp_pitch = lerpf(_susp_pitch, terrain_pitch + dynamic_pitch, blend)
	_susp_roll = lerpf(_susp_roll, terrain_roll + dynamic_roll, blend)
	_susp_y_offset = lerpf(_susp_y_offset, terrain_y, blend)

	_chassis_pivot.position.y = _susp_y_offset
	_chassis_pivot.rotation = Vector3(_susp_pitch, 0.0, _susp_roll)

	# Spin & steer any discovered wheel sub-meshes
	_wheel_spin_angle = fmod(_wheel_spin_angle + (_forward_speed / 0.36) * delta, TAU)
	for w: Node3D in _front_wheels:
		if is_instance_valid(w):
			w.rotation.y = _smoothed_steer * 0.45
			w.rotation.x = _wheel_spin_angle
	for w: Node3D in _rear_wheels:
		if is_instance_valid(w):
			w.rotation.x = _wheel_spin_angle


# -----------------------------------------------------------------------------
# Headlights, Brake Lights, ZRP Roof Beacons & Procedural Horn
# -----------------------------------------------------------------------------
func _sync_night_headlights(force: bool) -> void:
	if _manual_headlight_override == 0:
		set_headlights_enabled(false, false)
		return
	if _manual_headlight_override == 1:
		set_headlights_enabled(true, false)
		return

	var night_detected: bool = false
	var tree: SceneTree = get_tree()
	if tree != null:
		for group_name: String in ["harare_lighting", "lighting"]:
			var nodes: Array[Node] = tree.get_nodes_in_group(group_name)
			for n: Node in nodes:
				if n.has_method("is_night"):
					night_detected = bool(n.call("is_night"))
					break
			if night_detected:
				break
		if not night_detected and tree.current_scene != null:
			var light_ctrl: Node = tree.current_scene.find_child("*Lighting*", true, false)
			if light_ctrl != null and light_ctrl.has_method("is_night"):
				night_detected = bool(light_ctrl.call("is_night"))

	if force or night_detected != _headlights_on:
		_headlights_on = night_detected
		_apply_headlight_visuals()


func _apply_headlight_visuals() -> void:
	if is_instance_valid(_headlight_spot_l):
		_headlight_spot_l.visible = _headlights_on
	if is_instance_valid(_headlight_spot_r):
		_headlight_spot_r.visible = _headlights_on
	if is_instance_valid(_headlight_mesh_l):
		_headlight_mesh_l.visible = _headlights_on
	if is_instance_valid(_headlight_mesh_r):
		_headlight_mesh_r.visible = _headlights_on


func _update_brake_and_beacon_lights(delta: float) -> void:
	if _taillight_mat != null:
		var brake_boost: float = 4.2 if _is_braking else (1.8 if _headlights_on else 0.15)
		_taillight_mat.emission_energy_multiplier = brake_boost
		if is_instance_valid(_taillight_mesh_l):
			_taillight_mesh_l.visible = _is_braking or _headlights_on
		if is_instance_valid(_taillight_mesh_r):
			_taillight_mesh_r.visible = _is_braking or _headlights_on

	if bool(_cfg.get("has_beacon", false)):
		var show_beacon: bool = _beacon_active or (_headlights_on and is_instance_valid(_driver))
		if show_beacon:
			_beacon_phase = fmod(_beacon_phase + delta * 9.0, TAU)
			var red_on: bool = sin(_beacon_phase) >= 0.0
			if is_instance_valid(_beacon_red_light):
				_beacon_red_light.visible = red_on
			if is_instance_valid(_beacon_blue_light):
				_beacon_blue_light.visible = not red_on
			if _beacon_red_mat != null:
				_beacon_red_mat.emission_energy_multiplier = 5.0 if red_on else 0.3
			if _beacon_blue_mat != null:
				_beacon_blue_mat.emission_energy_multiplier = 5.0 if not red_on else 0.3
		else:
			if is_instance_valid(_beacon_red_light):
				_beacon_red_light.visible = false
			if is_instance_valid(_beacon_blue_light):
				_beacon_blue_light.visible = false
			if _beacon_red_mat != null:
				_beacon_red_mat.emission_energy_multiplier = 0.2
			if _beacon_blue_mat != null:
				_beacon_blue_mat.emission_energy_multiplier = 0.2


func _update_horn_audio() -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(_horn_player):
		return
	if _horn_active:
		if not _horn_player.playing:
			_horn_player.play()
			_horn_playback = _horn_player.get_stream_playback() as AudioStreamGeneratorPlayback
		if _horn_playback != null:
			var frames_avail: int = _horn_playback.get_frames_available()
			var freq_a: float = float(_cfg.get("horn_freq_a", 370.0))
			var freq_b: float = float(_cfg.get("horn_freq_b", 466.0))
			var sample_rate: float = 22050.0
			for _i: int in range(mini(frames_avail, 512)):
				_horn_phase_a = fmod(_horn_phase_a + freq_a / sample_rate, 1.0)
				_horn_phase_b = fmod(_horn_phase_b + freq_b / sample_rate, 1.0)
				var s_a: float = sin(_horn_phase_a * TAU) + 0.35 * sin(_horn_phase_a * TAU * 3.0)
				var s_b: float = sin(_horn_phase_b * TAU) + 0.30 * sin(_horn_phase_b * TAU * 2.0)
				var sample: float = clampf((s_a + s_b) * 0.22, -0.65, 0.65)
				_horn_playback.push_frame(Vector2(sample, sample))
	elif _horn_player.playing:
		_horn_player.stop()
		_horn_playback = null


# -----------------------------------------------------------------------------
# Node Construction & GLB Loading
# -----------------------------------------------------------------------------
func _build_collision_body() -> void:
	_collision_shape = CollisionShape3D.new()
	_collision_shape.name = "VehicleCollision"
	var box := BoxShape3D.new()
	box.size = _cfg.get("box_size", Vector3(1.88, 1.80, 4.80))
	_collision_shape.shape = box
	_collision_shape.position = Vector3(0.0, float(_cfg.get("box_center_y", 0.95)), 0.0)
	add_child(_collision_shape)


func _build_chassis_and_seat() -> void:
	_chassis_pivot = Node3D.new()
	_chassis_pivot.name = "ChassisPivot"
	add_child(_chassis_pivot)

	_driver_seat = Marker3D.new()
	_driver_seat.name = "DriverSeat"
	_driver_seat.position = _cfg.get("driver_seat", Vector3(-0.45, 0.78, 0.85))
	_chassis_pivot.add_child(_driver_seat)


func _load_vehicle_glb() -> void:
	var glb_file: String = String(_cfg.get("file", "harare_kombi.glb"))
	var resolved_path: String = ""
	for dir_path: String in VEHICLE_ASSET_DIRS:
		var candidate: String = "%s/%s" % [dir_path, glb_file]
		if ResourceLoader.exists(candidate, "PackedScene") or FileAccess.file_exists(candidate) or FileAccess.file_exists(ProjectSettings.globalize_path(candidate)):
			resolved_path = candidate
			break

	var model: Node3D = null
	if not resolved_path.is_empty():
		model = _instantiate_glb(resolved_path)

	if model == null:
		# Clean minimal geometric fallback if GLB is unavailable in isolated test
		model = _build_fallback_chassis_mesh()

	model.name = "VehicleVisual"
	model.position = Vector3(0.0, float(_cfg.get("y_offset", 0.0)), 0.0)
	_chassis_pivot.add_child(model)
	_visual_root = model
	_discover_wheels(model)


func _discover_wheels(root: Node) -> void:
	_front_wheels.clear()
	_rear_wheels.clear()
	if root == null:
		return
	for node: Node in root.find_children("*", "Node3D", true, false):
		var n3d: Node3D = node as Node3D
		if n3d == null:
			continue
		var lname: String = n3d.name.to_lower()
		if lname.contains("wheel") or lname.contains("tire") or lname.contains("tyre"):
			if lname.contains("fl") or lname.contains("fr") or lname.contains("front") or n3d.position.z > 0.2:
				_front_wheels.append(n3d)
			else:
				_rear_wheels.append(n3d)


func _build_lights_and_beacons() -> void:
	var hl_l: Vector3 = _cfg.get("headlight_l", Vector3(-0.62, 0.90, 2.45))
	var hl_r: Vector3 = _cfg.get("headlight_r", Vector3(0.62, 0.90, 2.45))
	var tl_l: Vector3 = _cfg.get("taillight_l", Vector3(-0.70, 0.85, -2.35))
	var tl_r: Vector3 = _cfg.get("taillight_r", Vector3(0.70, 0.85, -2.35))

	# Twin forward headlight spotlights (+Z forward -> rotate 180° around Y since SpotLight aims -Z)
	_headlight_spot_l = _create_headlight_spot("HeadlightSpotL", hl_l + Vector3(0.0, 0.02, 0.06))
	_headlight_spot_r = _create_headlight_spot("HeadlightSpotR", hl_r + Vector3(0.0, 0.02, 0.06))
	_chassis_pivot.add_child(_headlight_spot_l)
	_chassis_pivot.add_child(_headlight_spot_r)

	var hl_mat := StandardMaterial3D.new()
	hl_mat.albedo_color = Color(1.0, 0.96, 0.84)
	hl_mat.emission_enabled = true
	hl_mat.emission = Color(1.0, 0.94, 0.78)
	hl_mat.emission_energy_multiplier = 3.5

	_headlight_mesh_l = _create_lens_mesh("HeadlightLensL", hl_l, Vector3(0.24, 0.14, 0.06), hl_mat)
	_headlight_mesh_r = _create_lens_mesh("HeadlightLensR", hl_r, Vector3(0.24, 0.14, 0.06), hl_mat)
	_chassis_pivot.add_child(_headlight_mesh_l)
	_chassis_pivot.add_child(_headlight_mesh_r)

	_taillight_mat = StandardMaterial3D.new()
	_taillight_mat.albedo_color = Color(0.85, 0.08, 0.08)
	_taillight_mat.emission_enabled = true
	_taillight_mat.emission = Color(1.0, 0.12, 0.08)
	_taillight_mat.emission_energy_multiplier = 1.6

	_taillight_mesh_l = _create_lens_mesh("TaillightLensL", tl_l, Vector3(0.26, 0.12, 0.06), _taillight_mat)
	_taillight_mesh_r = _create_lens_mesh("TaillightLensR", tl_r, Vector3(0.26, 0.12, 0.06), _taillight_mat)
	_chassis_pivot.add_child(_taillight_mesh_l)
	_chassis_pivot.add_child(_taillight_mesh_r)

	if bool(_cfg.get("has_beacon", false)):
		var by: float = float(_cfg.get("beacon_y", 2.86))
		var bz: float = float(_cfg.get("beacon_z", 0.35))
		_beacon_red_mat = StandardMaterial3D.new()
		_beacon_red_mat.albedo_color = Color(0.95, 0.1, 0.1)
		_beacon_red_mat.emission_enabled = true
		_beacon_red_mat.emission = Color(1.0, 0.1, 0.1)
		_beacon_red_mat.emission_energy_multiplier = 0.2

		_beacon_blue_mat = StandardMaterial3D.new()
		_beacon_blue_mat.albedo_color = Color(0.1, 0.35, 1.0)
		_beacon_blue_mat.emission_enabled = true
		_beacon_blue_mat.emission = Color(0.12, 0.45, 1.0)
		_beacon_blue_mat.emission_energy_multiplier = 0.2

		_chassis_pivot.add_child(_create_lens_mesh("BeaconRedMesh", Vector3(-0.28, by, bz), Vector3(0.32, 0.10, 0.16), _beacon_red_mat))
		_chassis_pivot.add_child(_create_lens_mesh("BeaconBlueMesh", Vector3(0.28, by, bz), Vector3(0.32, 0.10, 0.16), _beacon_blue_mat))

		_beacon_red_light = OmniLight3D.new()
		_beacon_red_light.name = "BeaconRedLight"
		_beacon_red_light.position = Vector3(-0.30, by + 0.12, bz)
		_beacon_red_light.light_color = Color(1.0, 0.15, 0.12)
		_beacon_red_light.light_energy = 2.6
		_beacon_red_light.omni_range = 10.0
		_beacon_red_light.visible = false
		_chassis_pivot.add_child(_beacon_red_light)

		_beacon_blue_light = OmniLight3D.new()
		_beacon_blue_light.name = "BeaconBlueLight"
		_beacon_blue_light.position = Vector3(0.30, by + 0.12, bz)
		_beacon_blue_light.light_color = Color(0.15, 0.48, 1.0)
		_beacon_blue_light.light_energy = 2.6
		_beacon_blue_light.omni_range = 10.0
		_beacon_blue_light.visible = false
		_chassis_pivot.add_child(_beacon_blue_light)


func _create_headlight_spot(light_name: String, pos: Vector3) -> SpotLight3D:
	var spot := SpotLight3D.new()
	spot.name = light_name
	spot.position = pos
	spot.rotation = Vector3(deg_to_rad(-8.0), PI, 0.0)
	spot.light_color = Color(1.0, 0.94, 0.80)
	spot.light_energy = 5.5
	spot.spot_range = 42.0
	spot.spot_angle = 36.0
	spot.spot_attenuation = 1.35
	spot.shadow_enabled = false
	spot.visible = false
	return spot


func _create_lens_mesh(mesh_name: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	return mi


func _build_chase_camera() -> void:
	_chase_rig = Node3D.new()
	_chase_rig.name = "ChaseCameraRig"
	_chase_rig.set_as_top_level(true)
	add_child(_chase_rig)
	_chase_rig.global_position = global_position + Vector3(0.0, float(_cfg.get("cam_height", 2.6)), 0.0)
	_chase_rig.rotation = Vector3(_cam_pitch, rotation.y + PI, 0.0)

	_chase_spring = SpringArm3D.new()
	_chase_spring.name = "ChaseSpringArm"
	_chase_spring.collision_mask = WORLD_COLLISION_MASK
	_chase_spring.spring_length = float(_cfg.get("cam_distance", 7.2))
	_chase_spring.margin = 0.25
	_chase_spring.add_excluded_object(get_rid())
	_chase_rig.add_child(_chase_spring)

	_chase_camera = Camera3D.new()
	_chase_camera.name = "ChaseCamera"
	_chase_camera.fov = chase_base_fov
	_chase_camera.current = false
	_chase_spring.add_child(_chase_camera)


func _build_horn_audio() -> void:
	_horn_player = AudioStreamPlayer3D.new()
	_horn_player.name = "HornAudio"
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.12
	_horn_player.stream = gen
	_horn_player.unit_size = 18.0
	_horn_player.max_distance = 65.0
	add_child(_horn_player)


func _instantiate_glb(res_path: String) -> Node3D:
	if ResourceLoader.exists(res_path, "PackedScene"):
		var packed: PackedScene = ResourceLoader.load(res_path, "PackedScene") as PackedScene
		if packed != null:
			var inst: Node3D = packed.instantiate() as Node3D
			if inst != null:
				return inst
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	var gltf_doc := GLTFDocument.new()
	var gltf_state := GLTFState.new()
	if gltf_doc.append_from_file(abs_path, gltf_state) != OK:
		return null
	return gltf_doc.generate_scene(gltf_state) as Node3D


func _build_fallback_chassis_mesh() -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = _cfg.get("box_size", Vector3(1.88, 1.80, 4.80))
	mi.mesh = bm
	mi.position = Vector3(0.0, float(_cfg.get("box_center_y", 0.95)), 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.92, 0.94) if vehicle_kind == "harare_kombi" else (Color(0.18, 0.28, 0.56) if vehicle_kind == "zrp_patrol_van" else Color(0.68, 0.16, 0.18))
	mat.roughness = 0.72
	mat.metallic = 0.0
	mi.material_override = mat
	root.add_child(mi)
	return root
