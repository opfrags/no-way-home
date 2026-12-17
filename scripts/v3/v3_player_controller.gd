class_name V3PlayerController
extends CharacterBody3D
## =============================================================================
## No Way Home (V3) — Playable Character Controller (Phase 2: Slide & Crouch)
## -----------------------------------------------------------------------------
## Grounded 3rd-person locomotion controller with:
##   - Distinct states: "idle", "walk", "run", "slide", "crouch",
##     "crouch_walk", "jump_takeoff", "air", "land"
##   - Sprint-Slide (C / Ctrl while running): burst momentum, lowered capsule
##     collision height, friction deceleration, and smooth recovery
##   - Crouch & Crouch-Walk (C / Ctrl while standing/walking) with headroom check
##   - Smooth ground snapping (floor_snap_length = 0.35, floor_max_angle = 48°)
##   - Smooth 3rd-person orbit camera (SpringArm3D + mouse look + scroll zoom)
##   - Tab key to cycle playable characters (Freya, Munashe, Tariro, Gary)
##   - Public API: teleport_to(), set_input_locked(), get_locomotion_state()
## =============================================================================

signal locomotion_state_changed(new_state: String, previous_state: String)
signal character_changed(character_id: String, display_name: String)
signal input_lock_changed(locked: bool)

@export_group("Locomotion")
@export var walk_speed: float = 2.0
@export var sprint_speed: float = 5.5
@export var crouch_speed: float = 1.25
@export var acceleration: float = 18.0
@export var air_acceleration: float = 6.5
@export var friction: float = 22.0
@export var rotation_speed: float = 12.0
@export var jump_velocity: float = 5.6
@export var gravity_scale: float = 1.25
@export var coyote_time: float = 0.10
@export var jump_buffer_time: float = 0.10
@export var takeoff_duration: float = 0.07
@export var land_duration: float = 0.16

@export_group("Slide & Crouch")
@export var slide_initial_speed: float = 7.4
@export var slide_min_trigger_speed: float = 3.2
@export var slide_end_speed: float = 1.6
@export var slide_duration: float = 0.65
@export var slide_friction: float = 7.2
@export var slide_steer_factor: float = 0.35
@export var slide_cooldown: float = 0.55
@export var standing_capsule_height: float = 1.80
@export var crouch_capsule_height: float = 1.22
@export var slide_capsule_height: float = 0.95
@export var capsule_lerp_speed: float = 14.0

@export_group("Camera")
@export var mouse_sensitivity: float = 0.0022
@export var keyboard_look_speed: float = 2.4
@export var min_pitch_deg: float = -55.0
@export var max_pitch_deg: float = 65.0
@export var default_zoom: float = 4.5
@export var min_zoom: float = 2.2
@export var max_zoom: float = 9.0
@export var zoom_step: float = 0.55
@export var zoom_smooth_speed: float = 10.0
@export var camera_height: float = 1.55
@export var crouch_camera_height: float = 1.12
@export var slide_camera_height: float = 0.92
@export var camera_follow_speed: float = 18.0
@export var base_fov: float = 72.0
@export var sprint_fov: float = 80.0
@export var slide_fov: float = 83.0
@export var capture_mouse_on_ready: bool = true

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var animation_driver: V3AnimationDriver = $AnimationDriver
@onready var camera_rig: Node3D = $CameraRig
@onready var spring_arm: SpringArm3D = $CameraRig/SpringArm3D
@onready var camera: Camera3D = $CameraRig/SpringArm3D/Camera3D

var _gravity: float = 9.8
var _input_locked: bool = false
var _locomotion_state: String = "idle"

# Camera orbit state
var _cam_yaw: float = 0.0
var _cam_pitch: float = -0.18
var _target_zoom: float = 4.5
var _current_camera_height: float = 1.55
var _rmb_orbiting: bool = false

# Jump / air / land state timers
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _takeoff_timer: float = 0.0
var _land_timer: float = 0.0
var _was_on_floor: bool = true
var _peak_fall_speed: float = 0.0
var _jump_pending_impulse: bool = false

# Slide & crouch state
var _is_sliding: bool = false
var _is_crouching: bool = false
var _slide_timer: float = 0.0
var _slide_cooldown_timer: float = 0.0
var _slide_direction: Vector3 = Vector3.FORWARD
var _current_capsule_height: float = 1.80
var _capsule_shape: CapsuleShape3D = null

# Edge-detection flags (so keyboard, gamepad, and headless tests share one path)
var _jump_was_down: bool = false
var _crouch_was_down: bool = false
var _tab_was_down: bool = false
var _prev_yaw: float = 0.0


func _ready() -> void:
	add_to_group("players")
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * gravity_scale

	# Physics grounding & slope stability (V3 requirements)
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(48.0)
	floor_stop_on_slope = true
	floor_constant_speed = true

	if is_instance_valid(collision_shape) and collision_shape.shape is CapsuleShape3D:
		# Duplicate shape per instance so height changes never mutate shared resources.
		_capsule_shape = (collision_shape.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
		collision_shape.shape = _capsule_shape
		_current_capsule_height = standing_capsule_height
		_apply_capsule_height(_current_capsule_height)

	_target_zoom = clampf(default_zoom, min_zoom, max_zoom)
	_current_camera_height = camera_height
	_cam_yaw = rotation.y
	_prev_yaw = rotation.y

	if is_instance_valid(camera_rig):
		camera_rig.set_as_top_level(true)
		camera_rig.global_position = global_position + Vector3(0.0, _current_camera_height, 0.0)
		camera_rig.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)

	if is_instance_valid(spring_arm):
		spring_arm.spring_length = _target_zoom
		spring_arm.add_excluded_object(get_rid())

	if is_instance_valid(camera):
		camera.fov = base_fov
		camera.current = true

	if is_instance_valid(animation_driver):
		animation_driver.character_loaded.connect(_on_character_loaded)

	if capture_mouse_on_ready and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


# -----------------------------------------------------------------------------
# Public API
# -----------------------------------------------------------------------------
## Teleports the player cleanly to world_pos with heading yaw_rad, resetting
## velocity, physics server transform, camera alignment, and transient states.
func teleport_to(world_pos: Vector3, yaw_rad: float = 0.0) -> void:
	global_position = world_pos
	rotation.y = yaw_rad
	velocity = Vector3.ZERO
	_sync_physics_transform()

	_cam_yaw = yaw_rad
	_prev_yaw = yaw_rad
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_takeoff_timer = 0.0
	_land_timer = 0.0
	_jump_pending_impulse = false
	_peak_fall_speed = 0.0
	_was_on_floor = true
	_is_sliding = false
	_is_crouching = false
	_slide_timer = 0.0
	_slide_cooldown_timer = 0.0
	_current_capsule_height = standing_capsule_height
	_apply_capsule_height(_current_capsule_height)
	_current_camera_height = camera_height

	if is_instance_valid(camera_rig):
		camera_rig.global_position = global_position + Vector3(0.0, _current_camera_height, 0.0)
		camera_rig.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)

	if is_instance_valid(animation_driver):
		animation_driver.reset_pose()
	_set_locomotion_state("idle")


## Locks or unlocks player movement, jump, slide/crouch, camera orbit/zoom,
## and Tab cycling (used when overlays such as the Q map are open).
func set_input_locked(locked: bool) -> void:
	if _input_locked == locked:
		return
	_input_locked = locked
	_rmb_orbiting = false
	_jump_buffer_timer = 0.0
	if locked:
		_is_sliding = false
		_slide_timer = 0.0
	if DisplayServer.get_name() != "headless":
		if locked:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		elif capture_mouse_on_ready:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	input_lock_changed.emit(locked)


func is_input_locked() -> bool:
	return _input_locked


## Returns the current locomotion state:
## "idle", "walk", "run", "slide", "crouch", "crouch_walk",
## "jump_takeoff", "air", or "land".
func get_locomotion_state() -> String:
	return _locomotion_state


func get_planar_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func is_sliding() -> bool:
	return _is_sliding


func is_crouching() -> bool:
	return _is_crouching


func get_capsule_height() -> float:
	return _current_capsule_height


func cycle_character() -> String:
	if not is_instance_valid(animation_driver):
		return ""
	return animation_driver.cycle_character()


func select_character(character_id: String) -> bool:
	if not is_instance_valid(animation_driver):
		return false
	return animation_driver.load_character(character_id)


func get_active_character_id() -> String:
	if not is_instance_valid(animation_driver):
		return ""
	return animation_driver.get_active_character_id()


func get_active_character_name() -> String:
	if not is_instance_valid(animation_driver):
		return ""
	return animation_driver.get_active_character_name()


func get_available_characters() -> Array[String]:
	if not is_instance_valid(animation_driver):
		return []
	return animation_driver.get_available_characters()


func get_camera() -> Camera3D:
	return camera


func get_character_visual() -> Node3D:
	if not is_instance_valid(animation_driver):
		return null
	return animation_driver.get_character_visual()


# -----------------------------------------------------------------------------
# Input Handling (Orbit Camera, Zoom, Mouse Capture)
# -----------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if _input_locked:
		return

	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED or _rmb_orbiting:
			_cam_yaw -= motion.relative.x * mouse_sensitivity
			_cam_pitch = clampf(
				_cam_pitch - motion.relative.y * mouse_sensitivity,
				deg_to_rad(min_pitch_deg),
				deg_to_rad(max_pitch_deg)
			)

	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_zoom = clampf(_target_zoom - zoom_step, min_zoom, max_zoom)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_zoom = clampf(_target_zoom + zoom_step, min_zoom, max_zoom)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_orbiting = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if capture_mouse_on_ready and DisplayServer.get_name() != "headless":
				if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
					Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.physical_keycode == KEY_ESCAPE:
			if DisplayServer.get_name() != "headless":
				if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
					Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


# -----------------------------------------------------------------------------
# Physics & Locomotion State Machine
# -----------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	var grounded: bool = is_on_floor()

	if grounded:
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		if velocity.y < 0.0:
			_peak_fall_speed = maxf(_peak_fall_speed, -velocity.y)
		velocity.y -= _gravity * delta

	if _slide_cooldown_timer > 0.0:
		_slide_cooldown_timer = maxf(0.0, _slide_cooldown_timer - delta)

	var move_input: Vector2 = Vector2.ZERO
	var wants_sprint: bool = false
	var crouch_down: bool = false
	var jump_down: bool = false
	var tab_down: bool = false

	if not _input_locked:
		move_input = _read_move_vector()
		wants_sprint = _is_sprint_pressed()
		crouch_down = _is_crouch_pressed()
		jump_down = _is_jump_pressed()
		tab_down = _is_tab_pressed()

	# Edge-triggered Tab character cycling
	if tab_down and not _tab_was_down:
		cycle_character()
	_tab_was_down = tab_down

	# Camera-relative wish direction
	var yaw_basis := Basis(Vector3.UP, _cam_yaw)
	var wish_dir: Vector3 = (yaw_basis * Vector3(move_input.x, 0.0, move_input.y))
	if wish_dir.length_squared() > 1.0:
		wish_dir = wish_dir.normalized()

	# Edge-triggered Sprint-Slide on C / Ctrl press while running on the floor
	var crouch_just_pressed: bool = crouch_down and not _crouch_was_down
	_crouch_was_down = crouch_down

	var current_planar_speed: float = get_planar_speed()
	if (
		crouch_just_pressed
		and grounded
		and not _is_sliding
		and _slide_cooldown_timer <= 0.0
		and (wants_sprint or current_planar_speed >= slide_min_trigger_speed)
		and current_planar_speed >= slide_min_trigger_speed
	):
		_start_slide(wish_dir)

	# Edge-triggered Jump (can also cancel out of a slide cleanly)
	if jump_down and not _jump_was_down:
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
	_jump_was_down = jump_down

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and not _jump_pending_impulse and _has_standing_headroom():
		_is_sliding = false
		_is_crouching = false
		_slide_timer = 0.0
		_jump_pending_impulse = true
		_takeoff_timer = takeoff_duration
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_land_timer = 0.0

	if _jump_pending_impulse:
		_takeoff_timer -= delta
		if _takeoff_timer <= 0.0:
			_jump_pending_impulse = false
			velocity.y = jump_velocity
			grounded = false

	if _land_timer > 0.0:
		_land_timer = maxf(0.0, _land_timer - delta)

	# Update Slide vs Crouch vs Normal Ground/Air movement
	if _is_sliding:
		_update_slide_physics(delta, grounded, wish_dir, crouch_down)
	else:
		if grounded:
			if crouch_down:
				_is_crouching = true
			elif _is_crouching and _has_standing_headroom():
				_is_crouching = false
		else:
			if _is_crouching and _has_standing_headroom():
				_is_crouching = false

		var target_speed: float = walk_speed
		if _is_crouching:
			target_speed = crouch_speed
		elif wants_sprint:
			target_speed = sprint_speed

		var accel_rate: float = acceleration if grounded else air_acceleration
		if wish_dir.length_squared() > 0.0001:
			velocity.x = move_toward(velocity.x, wish_dir.x * target_speed, accel_rate * delta)
			velocity.z = move_toward(velocity.z, wish_dir.z * target_speed, accel_rate * delta)
			var target_yaw: float = atan2(wish_dir.x, wish_dir.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, clampf(rotation_speed * delta, 0.0, 1.0))
		else:
			var decel: float = friction if grounded else (air_acceleration * 0.45)
			velocity.x = move_toward(velocity.x, 0.0, decel * delta)
			velocity.z = move_toward(velocity.z, 0.0, decel * delta)

	# Smoothly adjust collision capsule height for slide / crouch / standing
	var desired_capsule_h: float = standing_capsule_height
	if _is_sliding:
		desired_capsule_h = slide_capsule_height
	elif _is_crouching:
		desired_capsule_h = crouch_capsule_height
	_current_capsule_height = lerpf(
		_current_capsule_height,
		desired_capsule_h,
		clampf(capsule_lerp_speed * delta, 0.0, 1.0)
	)
	_apply_capsule_height(_current_capsule_height)

	move_and_slide()

	var now_grounded: bool = is_on_floor()
	if now_grounded and not _was_on_floor:
		_land_timer = land_duration
		if is_instance_valid(animation_driver):
			animation_driver.notify_landed(_peak_fall_speed)
		_peak_fall_speed = 0.0

	var yaw_delta: float = angle_difference(_prev_yaw, rotation.y)
	var turn_rate: float = yaw_delta / maxf(delta, 0.0001)
	_prev_yaw = rotation.y

	var planar_speed: float = get_planar_speed()
	var next_state: String = _resolve_locomotion_state(now_grounded, planar_speed, wants_sprint)
	_set_locomotion_state(next_state)

	if is_instance_valid(animation_driver):
		animation_driver.update_locomotion(
			delta,
			_locomotion_state,
			planar_speed,
			velocity.y,
			turn_rate,
			walk_speed,
			sprint_speed
		)

	_was_on_floor = now_grounded


func _process(delta: float) -> void:
	if not _input_locked:
		var look_vec: Vector2 = _read_look_vector()
		if look_vec != Vector2.ZERO:
			_cam_yaw -= look_vec.x * keyboard_look_speed * delta
			_cam_pitch = clampf(
				_cam_pitch - look_vec.y * keyboard_look_speed * delta,
				deg_to_rad(min_pitch_deg),
				deg_to_rad(max_pitch_deg)
			)

	var target_cam_h: float = camera_height
	if _is_sliding:
		target_cam_h = slide_camera_height
	elif _is_crouching:
		target_cam_h = crouch_camera_height
	_current_camera_height = lerpf(_current_camera_height, target_cam_h, clampf(12.0 * delta, 0.0, 1.0))

	if is_instance_valid(camera_rig):
		var target_pos: Vector3 = global_position + Vector3(0.0, _current_camera_height, 0.0)
		var follow_alpha: float = clampf(camera_follow_speed * delta, 0.0, 1.0)
		camera_rig.global_position = camera_rig.global_position.lerp(target_pos, follow_alpha)
		camera_rig.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)

	if is_instance_valid(spring_arm):
		spring_arm.spring_length = lerpf(
			spring_arm.spring_length,
			_target_zoom,
			clampf(zoom_smooth_speed * delta, 0.0, 1.0)
		)

	if is_instance_valid(camera):
		var target_fov: float = base_fov
		if _locomotion_state == "slide":
			target_fov = slide_fov
		elif _locomotion_state == "run":
			target_fov = sprint_fov
		camera.fov = lerpf(camera.fov, target_fov, clampf(8.0 * delta, 0.0, 1.0))


# -----------------------------------------------------------------------------
# Slide & Headroom Helpers
# -----------------------------------------------------------------------------
func _start_slide(wish_dir: Vector3) -> void:
	_is_sliding = true
	_is_crouching = false
	_slide_timer = slide_duration
	_slide_cooldown_timer = slide_cooldown
	_land_timer = 0.0

	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	if wish_dir.length_squared() > 0.01:
		_slide_direction = wish_dir.normalized()
	elif horiz_vel.length_squared() > 0.01:
		_slide_direction = horiz_vel.normalized()
	else:
		_slide_direction = Vector3(sin(rotation.y), 0.0, cos(rotation.y)).normalized()

	var burst_speed: float = maxf(horiz_vel.length(), slide_initial_speed)
	velocity.x = _slide_direction.x * burst_speed
	velocity.z = _slide_direction.z * burst_speed
	rotation.y = atan2(_slide_direction.x, _slide_direction.z)


func _update_slide_physics(delta: float, grounded: bool, wish_dir: Vector3, crouch_down: bool) -> void:
	_slide_timer -= delta
	if not grounded:
		_is_sliding = false
		return

	# Gentle steering along the slide arc
	if wish_dir.length_squared() > 0.01:
		_slide_direction = _slide_direction.lerp(wish_dir.normalized(), clampf(slide_steer_factor * delta * 5.0, 0.0, 1.0)).normalized()

	var current_speed: float = get_planar_speed()
	var next_speed: float = move_toward(current_speed, 0.0, slide_friction * delta)
	velocity.x = _slide_direction.x * next_speed
	velocity.z = _slide_direction.z * next_speed
	rotation.y = lerp_angle(rotation.y, atan2(_slide_direction.x, _slide_direction.z), clampf(10.0 * delta, 0.0, 1.0))

	if _slide_timer <= 0.0 or next_speed <= slide_end_speed:
		_is_sliding = false
		if crouch_down or not _has_standing_headroom():
			_is_crouching = true


func _apply_capsule_height(height: float) -> void:
	if _capsule_shape == null or not is_instance_valid(collision_shape):
		return
	var clamped_h: float = maxf(height, _capsule_shape.radius * 2.0 + 0.05)
	_capsule_shape.height = clamped_h
	collision_shape.position.y = clamped_h * 0.5


func _has_standing_headroom() -> bool:
	var world_3d: World3D = get_world_3d()
	if world_3d == null:
		return true
	var space_state: PhysicsDirectSpaceState3D = world_3d.direct_space_state
	if space_state == null:
		return true
	var ray_from: Vector3 = global_position + Vector3(0.0, 0.4, 0.0)
	var ray_to: Vector3 = global_position + Vector3(0.0, standing_capsule_height + 0.05, 0.0)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_from, ray_to, collision_mask)
	query.exclude = [get_rid()]
	var hit: Dictionary = space_state.intersect_ray(query)
	return hit.is_empty()


# -----------------------------------------------------------------------------
# Internal Helpers
# -----------------------------------------------------------------------------
func _resolve_locomotion_state(grounded: bool, planar_speed: float, wants_sprint: bool) -> String:
	if _jump_pending_impulse:
		return "jump_takeoff"
	if not grounded:
		return "air"
	if _is_sliding:
		return "slide"
	if _is_crouching:
		return "crouch_walk" if planar_speed >= 0.12 else "crouch"
	if _land_timer > 0.0 and planar_speed < walk_speed * 0.85:
		return "land"
	if planar_speed >= 0.12:
		if wants_sprint and planar_speed > walk_speed + 0.6:
			return "run"
		return "walk"
	if _land_timer > 0.0:
		return "land"
	return "idle"


func _set_locomotion_state(new_state: String) -> void:
	if new_state == _locomotion_state:
		return
	var prev: String = _locomotion_state
	_locomotion_state = new_state
	locomotion_state_changed.emit(new_state, prev)


func _on_character_loaded(character_id: String, display_name: String, _rig_mode: String) -> void:
	character_changed.emit(character_id, display_name)


func _sync_physics_transform() -> void:
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)


func _read_move_vector() -> Vector2:
	if (
		InputMap.has_action(&"p1_move_left")
		and InputMap.has_action(&"p1_move_right")
		and InputMap.has_action(&"p1_move_forward")
		and InputMap.has_action(&"p1_move_back")
	):
		var v: Vector2 = Input.get_vector(&"p1_move_left", &"p1_move_right", &"p1_move_forward", &"p1_move_back")
		if v != Vector2.ZERO:
			return v
	var x: float = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var y: float = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	return Vector2(x, y)


func _read_look_vector() -> Vector2:
	if (
		InputMap.has_action(&"p1_look_left")
		and InputMap.has_action(&"p1_look_right")
		and InputMap.has_action(&"p1_look_up")
		and InputMap.has_action(&"p1_look_down")
	):
		var v: Vector2 = Input.get_vector(&"p1_look_left", &"p1_look_right", &"p1_look_up", &"p1_look_down")
		if v != Vector2.ZERO:
			return v
	var x: float = float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT))
	var y: float = float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP))
	return Vector2(x, y)


func _is_sprint_pressed() -> bool:
	if InputMap.has_action(&"p1_sprint") and Input.is_action_pressed(&"p1_sprint"):
		return true
	return Input.is_physical_key_pressed(KEY_SHIFT)


func _is_crouch_pressed() -> bool:
	if InputMap.has_action(&"p1_crouch") and Input.is_action_pressed(&"p1_crouch"):
		return true
	return Input.is_physical_key_pressed(KEY_C) or Input.is_physical_key_pressed(KEY_CTRL)


func _is_jump_pressed() -> bool:
	if InputMap.has_action(&"p1_jump") and Input.is_action_pressed(&"p1_jump"):
		return true
	return Input.is_physical_key_pressed(KEY_SPACE)


func _is_tab_pressed() -> bool:
	if InputMap.has_action(&"p1_switch_character") and Input.is_action_pressed(&"p1_switch_character"):
		return true
	return Input.is_physical_key_pressed(KEY_TAB)
