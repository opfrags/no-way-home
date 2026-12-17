class_name V5PlayerController
extends CharacterBody3D
## =============================================================================
## No Way Home (V5) — Full-Joint Playable Character Controller, Building Wall
## Collision & Seamless CBD Interior Walk Integration
## -----------------------------------------------------------------------------
## Upgrades V4PlayerController for V5 Harare CBD:
##   - Uses V5AnimationDriver directly (auto-upgrades or creates V5AnimationDriver
##     if absent, exposing full-joint GTA 6 biomechanics across all 15 states)
##   - Enforces clean collision against all StaticBody3D building walls & floors
##     (layer 1 world/buildings + layer 3 vehicles/props, snag-free wall sliding,
##     capsule auto-provisioning, anti-tunneling slide/roll clamping)
##   - Seamless enterable CBD interior support:
##       * Fits cleanly through physical open doorways (0.34m capsule radius)
##       * Automatic indoor ceiling detection with smooth indoor camera pull-in
##         so SpringArm3D never clips outside interior walls
##       * Native integration with V4EnterableInteriors (Eastgate, Joina City,
##         RBZ Lobby, etc.) for both [E] doorway entry and optional walk-in
##         threshold transitions
## =============================================================================

signal locomotion_state_changed(new_state: String, previous_state: String)
signal character_changed(character_id: String, display_name: String)
signal input_lock_changed(locked: bool)
signal interacted(world_position: Vector3, facing_direction: Vector3)
signal vehicle_entered(vehicle: Node3D)
signal vehicle_exited(vehicle: Node3D)
signal wall_collided(collider: Object, normal: Vector3)
signal interior_state_changed(inside_interior: bool, interior_id: String)
signal punched(punch_clip: String)

@export_group("Locomotion")
@export var walk_speed: float = 2.1
@export var jog_speed: float = 4.0
@export var sprint_speed: float = 6.2
@export var crouch_speed: float = 1.25
@export var strafe_speed: float = 2.4
@export var acceleration: float = 12.0
@export var air_acceleration: float = 6.5
@export var friction: float = 14.5
@export var rotation_speed: float = 10.5
@export var jump_velocity: float = 5.7
@export var gravity_scale: float = 1.25
@export var coyote_time: float = 0.10
@export var jump_buffer_time: float = 0.10
@export var takeoff_duration: float = 0.07
@export var land_duration: float = 0.16
@export var roll_duration: float = 0.52
@export var roll_min_fall_speed: float = 7.2
@export var roll_forward_speed: float = 4.6
@export var interact_duration: float = 0.52
@export var interact_range: float = 2.8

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
@export var capsule_radius: float = 0.34
@export var capsule_lerp_speed: float = 14.0

@export_group("Camera & Interiors")
@export var mouse_sensitivity: float = 0.0022
@export var keyboard_look_speed: float = 2.4
@export var min_pitch_deg: float = -55.0
@export var max_pitch_deg: float = 65.0
@export var default_zoom: float = 4.5
@export var interior_zoom: float = 2.65
@export var min_zoom: float = 1.8
@export var max_zoom: float = 9.0
@export var zoom_step: float = 0.55
@export var zoom_smooth_speed: float = 10.0
@export var camera_height: float = 1.55
@export var interior_camera_height: float = 1.48
@export var crouch_camera_height: float = 1.12
@export var slide_camera_height: float = 0.92
@export var camera_follow_speed: float = 18.0
@export var base_fov: float = 72.0
@export var sprint_fov: float = 80.0
@export var slide_fov: float = 83.0
@export var capture_mouse_on_ready: bool = true
@export var indoor_ceiling_probe_height: float = 8.5

@export_group("Combat")
@export var punch_combo_window: float = 0.65
@export var punch_step_speed: float = 2.4
@export var punch_step_duration: float = 0.14

@export_group("Vehicles")
@export var vehicle_search_radius: float = 4.8

@export_group("CBD Spawn")
## Clear First Street Mall granite/brick pedestrian sidewalk (zero handrails or road lanes).
@export var default_cbd_sidewalk_spawn: Vector3 = Vector3(-308.0, 0.17, -18.0)

var collision_shape: CollisionShape3D = null
var animation_driver: V5AnimationDriver = null
var camera_rig: Node3D = null
var spring_arm: SpringArm3D = null
var camera: Camera3D = null

var _gravity: float = 9.8
var _input_locked: bool = false
var is_dialogue_open: bool = false
var _locomotion_state: String = "idle"

# Camera orbit state
var _cam_yaw: float = 0.0
var _cam_pitch: float = -0.18
var _target_zoom: float = 4.5
var _current_camera_height: float = 1.55
var _rmb_orbiting: bool = false

# Jump / air / land / roll state timers
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _takeoff_timer: float = 0.0
var _land_timer: float = 0.0
var _roll_timer: float = 0.0
var _roll_direction: Vector3 = Vector3.FORWARD
var _was_on_floor: bool = true
var _peak_fall_speed: float = 0.0
var _jump_pending_impulse: bool = false

# Punch combat state (Left Jab -> Right Cross combo with forward step-in)
var _punch_combo_timer: float = 0.0
var _punch_step_timer: float = 0.0
var _punch_step_dir: Vector3 = Vector3.FORWARD
var _punch_step_vel_mag: float = 0.0

# Interact / strafe / turn state
var _interact_timer: float = 0.0
var _strafe_dir: float = 0.0
var _turn_in_place_rate: float = 0.0

# Slide & crouch state
var _is_sliding: bool = false
var _is_crouching: bool = false
var _slide_timer: float = 0.0
var _slide_cooldown_timer: float = 0.0
var _slide_direction: Vector3 = Vector3.FORWARD
var _current_capsule_height: float = 1.80
var _capsule_shape: CapsuleShape3D = null

# Active driveable vehicle state
var _current_vehicle: Node3D = null
var _vehicle_toggle_cooldown: float = 0.0

# Building wall collision & enterable interior tracking
var _is_touching_wall: bool = false
var _last_wall_normal: Vector3 = Vector3.ZERO
var _last_wall_collider: Object = null
var _wall_collision_count: int = 0
var _inside_interior: bool = false
var _current_interior_id: String = ""
var _indoor_ceiling_detected: bool = false
var _indoor_probe_cooldown: float = 0.0

# Edge-detection flags
var _jump_was_down: bool = false
var _crouch_was_down: bool = false
var _tab_was_down: bool = false
var _char_toggle_was_down: bool = false
var _interact_was_down: bool = false
var _vehicle_was_down: bool = false
var _punch_key_was_down: bool = false
var _prev_yaw: float = 0.0
var _prev_planar_speed: float = 0.0


func _ready() -> void:
	add_to_group("players")
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * gravity_scale

	# Ensure clean CharacterBody3D collision against all StaticBody3D building walls (layer 1)
	# and vehicles/props (layer 3) even when instantiated from code without a .tscn
	collision_layer = 2
	collision_mask = collision_mask | 1 | 4
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(48.0)
	floor_stop_on_slope = true
	floor_constant_speed = true
	safe_margin = 0.02
	wall_min_slide_angle = deg_to_rad(15.0)
	max_slides = 6

	_ensure_collision_capsule()
	_ensure_v5_animation_driver()
	_ensure_camera_rig()

	_target_zoom = clampf(default_zoom, min_zoom, max_zoom)
	_current_camera_height = camera_height
	_cam_yaw = rotation.y
	_prev_yaw = rotation.y

	if is_instance_valid(camera_rig):
		camera_rig.set_as_top_level(true)
		camera_rig.global_position = global_position + Vector3(0.0, _current_camera_height, 0.0)
		camera_rig.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)

	if is_instance_valid(spring_arm):
		spring_arm.collision_mask = 1
		spring_arm.spring_length = _target_zoom
		spring_arm.margin = 0.22
		spring_arm.add_excluded_object(get_rid())

	if is_instance_valid(camera):
		camera.fov = base_fov
		camera.current = true

	if is_instance_valid(animation_driver):
		if not animation_driver.character_loaded.is_connected(_on_character_loaded):
			animation_driver.character_loaded.connect(_on_character_loaded)

	if capture_mouse_on_ready and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _ensure_collision_capsule() -> void:
	collision_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision_shape == null:
		collision_shape = CollisionShape3D.new()
		collision_shape.name = "CollisionShape3D"
		var cap := CapsuleShape3D.new()
		cap.radius = capsule_radius
		cap.height = standing_capsule_height
		collision_shape.shape = cap
		collision_shape.position = Vector3(0.0, standing_capsule_height * 0.5, 0.0)
		add_child(collision_shape)

	if collision_shape.shape is CapsuleShape3D:
		_capsule_shape = (collision_shape.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
		_capsule_shape.radius = minf(_capsule_shape.radius, capsule_radius)
		collision_shape.shape = _capsule_shape
		_current_capsule_height = standing_capsule_height
		_apply_capsule_height(_current_capsule_height)


func _ensure_v5_animation_driver() -> void:
	var existing: Node = get_node_or_null("AnimationDriver")
	if existing is V5AnimationDriver:
		animation_driver = existing as V5AnimationDriver
		if animation_driver.get_skeleton() == null:
			animation_driver.load_default_character()
		return

	# Upgrade any legacy V4AnimationDriver child or create a fresh V5AnimationDriver directly
	if existing != null:
		existing.name = "LegacyAnimationDriver"
		existing.queue_free()

	animation_driver = V5AnimationDriver.new()
	animation_driver.name = "AnimationDriver"
	add_child(animation_driver)


func _ensure_camera_rig() -> void:
	camera_rig = get_node_or_null("CameraRig") as Node3D
	if camera_rig == null:
		camera_rig = Node3D.new()
		camera_rig.name = "CameraRig"
		camera_rig.position = Vector3(0.0, camera_height, 0.0)
		add_child(camera_rig)

	spring_arm = camera_rig.get_node_or_null("SpringArm3D") as SpringArm3D
	if spring_arm == null:
		spring_arm = SpringArm3D.new()
		spring_arm.name = "SpringArm3D"
		spring_arm.spring_length = default_zoom
		spring_arm.collision_mask = 1
		spring_arm.margin = 0.22
		camera_rig.add_child(spring_arm)

	camera = spring_arm.get_node_or_null("Camera3D") as Camera3D
	if camera == null:
		camera = Camera3D.new()
		camera.name = "Camera3D"
		camera.fov = base_fov
		spring_arm.add_child(camera)


# -----------------------------------------------------------------------------
# Public API
# -----------------------------------------------------------------------------
## Teleports the player cleanly to world_pos with heading yaw_rad, exiting any
## active vehicle first and resetting velocity, camera, and transient states.
## Teleports the player onto a clear paved Harare CBD sidewalk (First Street Mall promenade)
## with zero handrails, steps, or building geometry clipping through the character's legs.
func snap_to_clear_sidewalk(ground_height: float = 0.0, yaw_rad: float = 0.0) -> void:
	var target := Vector3(default_cbd_sidewalk_spawn.x, ground_height + default_cbd_sidewalk_spawn.y, default_cbd_sidewalk_spawn.z)
	teleport_to(target, yaw_rad)


func teleport_to(world_pos: Vector3, yaw_rad: float = 0.0) -> void:
	if is_driving():
		exit_vehicle()

	global_position = world_pos
	rotation.y = yaw_rad
	velocity = Vector3.ZERO
	_sync_physics_transform()

	_cam_yaw = yaw_rad
	_prev_yaw = yaw_rad
	_prev_planar_speed = 0.0
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_takeoff_timer = 0.0
	_land_timer = 0.0
	_roll_timer = 0.0
	_interact_timer = 0.0
	_punch_combo_timer = 0.0
	_punch_step_timer = 0.0
	_jump_pending_impulse = false
	_peak_fall_speed = 0.0
	_was_on_floor = true
	_is_sliding = false
	_is_crouching = false
	_slide_timer = 0.0
	_slide_cooldown_timer = 0.0
	_current_capsule_height = standing_capsule_height
	_apply_capsule_height(_current_capsule_height)
	_sync_interior_context()
	_current_camera_height = interior_camera_height if is_inside_interior() else camera_height

	if is_instance_valid(camera_rig):
		camera_rig.global_position = global_position + Vector3(0.0, _current_camera_height, 0.0)
		camera_rig.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)

	if is_instance_valid(animation_driver):
		animation_driver.reset_pose()
	_set_locomotion_state("idle")


func set_input_locked(locked: bool) -> void:
	if _input_locked == locked:
		return
	_input_locked = locked
	_rmb_orbiting = false
	_jump_buffer_timer = 0.0
	if locked:
		_is_sliding = false
		_slide_timer = 0.0
		_punch_step_timer = 0.0
		velocity.x = 0.0
		velocity.z = 0.0
	if DisplayServer.get_name() != "headless":
		if locked:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		elif capture_mouse_on_ready:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	input_lock_changed.emit(locked)


func is_input_locked() -> bool:
	return _input_locked or is_dialogue_open


func set_dialogue_open(open: bool) -> void:
	is_dialogue_open = open
	set_input_locked(open)


func get_is_dialogue_open() -> bool:
	return is_dialogue_open


func get_locomotion_state() -> String:
	return _locomotion_state


func get_planar_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func is_sliding() -> bool:
	return _is_sliding


func is_crouching() -> bool:
	return _is_crouching


func is_rolling() -> bool:
	return _roll_timer > 0.0


func is_interacting() -> bool:
	return _interact_timer > 0.0


func is_punching() -> bool:
	return is_instance_valid(animation_driver) and animation_driver.is_punching()


## Triggers Freya's alternating punch combo (punch_left jab -> punch_right cross)
## with a 0.65s combo window and subtle forward step-in momentum.
## Returns the triggered clip name ("punch_left" / "punch_right") or "" if blocked.
func trigger_punch(force_clip: String = "") -> String:
	if is_driving() or _is_sliding or _roll_timer > 0.0:
		return ""
	if not is_instance_valid(animation_driver):
		return ""
	var clip: String = animation_driver.trigger_punch(force_clip)
	if clip.is_empty():
		return ""
	_interact_timer = 0.0
	_punch_combo_timer = punch_combo_window
	if is_on_floor():
		_punch_step_dir = Vector3(sin(rotation.y), 0.0, cos(rotation.y)).normalized()
		_punch_step_timer = punch_step_duration
		_punch_step_vel_mag = punch_step_speed * (1.15 if clip == "punch_right" else 0.92)
	_set_locomotion_state(clip)
	punched.emit(clip)
	return clip


func is_driving() -> bool:
	return is_instance_valid(_current_vehicle)


func get_current_vehicle() -> Node3D:
	return _current_vehicle


func get_capsule_height() -> float:
	return _current_capsule_height


func get_animation_driver() -> V5AnimationDriver:
	return animation_driver


func get_resolved_bone_map() -> Dictionary:
	if is_instance_valid(animation_driver):
		return animation_driver.get_resolved_bone_map()
	return {}


func is_touching_building_wall() -> bool:
	return _is_touching_wall


func get_wall_collision_count() -> int:
	return _wall_collision_count


func get_last_wall_collision() -> Dictionary:
	return {
		"touching": _is_touching_wall,
		"collider": _last_wall_collider,
		"normal": _last_wall_normal,
		"count": _wall_collision_count,
	}


func is_inside_interior() -> bool:
	return _inside_interior or _indoor_ceiling_detected


func get_current_interior_id() -> String:
	return _current_interior_id


func set_interior_state(inside: bool, interior_id: String = "") -> void:
	var changed: bool = (_inside_interior != inside) or (_current_interior_id != interior_id)
	_inside_interior = inside
	_current_interior_id = interior_id if inside else ""
	if changed:
		interior_state_changed.emit(is_inside_interior(), _current_interior_id)


func cycle_character() -> String:
	if not is_instance_valid(animation_driver):
		return ""
	return animation_driver.cycle_character()


## Toggles live between "protagonist" (Streetwear Main Character) and "freya" (V9 Freya).
func toggle_character() -> String:
	if not is_instance_valid(animation_driver):
		return ""
	if animation_driver.has_method("toggle_protagonist_freya"):
		return String(animation_driver.call("toggle_protagonist_freya"))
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
	if is_driving() and _current_vehicle.has_method("get_chase_camera"):
		var v_cam: Camera3D = _current_vehicle.call("get_chase_camera") as Camera3D
		if is_instance_valid(v_cam):
			return v_cam
	return camera


func get_character_visual() -> Node3D:
	if not is_instance_valid(animation_driver):
		return null
	return animation_driver.get_character_visual()


## Triggers the Interact (E) gesture and notifies nearby interactables / CBD interiors.
func trigger_interact() -> void:
	if is_driving() or _is_sliding or _roll_timer > 0.0:
		return
	_interact_timer = interact_duration
	var facing := Vector3(sin(rotation.y), 0.0, cos(rotation.y)).normalized()
	interacted.emit(global_position, facing)

	var tree: SceneTree = get_tree()
	if tree != null:
		var best_node: Node = null
		var best_dist: float = interact_range
		for node: Node in tree.get_nodes_in_group("interactables"):
			if node is Node3D:
				var d: float = global_position.distance_to((node as Node3D).global_position)
				if d <= best_dist:
					best_dist = d
					best_node = node
		if best_node != null and best_node.has_method("on_player_interact"):
			best_node.call("on_player_interact", self)


## Finds the nearest unoccupied driveable vehicle within boarding range.
func get_nearby_driveable_vehicle() -> Node3D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var best: Node3D = null
	var best_dist: float = vehicle_search_radius
	for node: Node in tree.get_nodes_in_group("driveable_vehicles"):
		var v: Node3D = node as Node3D
		if v == null or not is_instance_valid(v):
			continue
		if v.has_method("is_occupied") and bool(v.call("is_occupied")):
			continue
		var max_r: float = vehicle_search_radius
		if v.has_method("get_interact_radius"):
			max_r = maxf(max_r, float(v.call("get_interact_radius")))
		var dist: float = global_position.distance_to(v.global_position)
		if dist <= max_r and dist < best_dist:
			best_dist = dist
			best = v
	return best


## Boards a V4DriveableVehicle cleanly into the seated driving pose.
func enter_vehicle(vehicle: Node3D) -> bool:
	if vehicle == null or not is_instance_valid(vehicle) or is_driving():
		return false
	if not vehicle.has_method("enter_driver"):
		return false
	if not bool(vehicle.call("enter_driver", self)):
		return false

	_current_vehicle = vehicle
	_vehicle_toggle_cooldown = 0.28
	_is_sliding = false
	_is_crouching = false
	_roll_timer = 0.0
	_interact_timer = 0.0
	_punch_combo_timer = 0.0
	_punch_step_timer = 0.0
	_jump_pending_impulse = false
	velocity = Vector3.ZERO

	if is_instance_valid(collision_shape):
		collision_shape.disabled = true
	if is_instance_valid(camera):
		camera.current = false

	_snap_to_driver_seat()
	_set_locomotion_state("driving")
	vehicle_entered.emit(vehicle)
	return true


## Exits the currently driven vehicle cleanly onto the sidewalk.
func exit_vehicle() -> bool:
	if not is_driving():
		return false
	var prev_vehicle: Node3D = _current_vehicle
	var exit_pos: Vector3 = global_position + Vector3(1.8, 0.1, 0.0)
	if prev_vehicle.has_method("exit_driver"):
		exit_pos = prev_vehicle.call("exit_driver") as Vector3

	var exit_yaw: float = prev_vehicle.rotation.y
	_current_vehicle = null
	_vehicle_toggle_cooldown = 0.28

	if is_instance_valid(collision_shape):
		collision_shape.disabled = false
	_current_capsule_height = standing_capsule_height
	_apply_capsule_height(_current_capsule_height)

	global_position = exit_pos
	rotation = Vector3(0.0, exit_yaw, 0.0)
	velocity = Vector3.ZERO
	_sync_physics_transform()

	_cam_yaw = exit_yaw + PI
	_prev_yaw = exit_yaw
	if is_instance_valid(camera_rig):
		camera_rig.global_position = global_position + Vector3(0.0, camera_height, 0.0)
		camera_rig.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)
	if is_instance_valid(camera):
		camera.current = true

	if is_instance_valid(animation_driver):
		animation_driver.reset_pose()
	_set_locomotion_state("idle")
	vehicle_exited.emit(prev_vehicle)
	return true


# -----------------------------------------------------------------------------
# Input Handling (Orbit Camera, Zoom, Mouse Capture)
# -----------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if is_input_locked() or is_driving():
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
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				trigger_punch()
			elif capture_mouse_on_ready and DisplayServer.get_name() != "headless":
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.physical_keycode == KEY_ESCAPE:
			if DisplayServer.get_name() != "headless":
				if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
					Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


# -----------------------------------------------------------------------------
# Physics & V5 Locomotion State Machine
# -----------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if _vehicle_toggle_cooldown > 0.0:
		_vehicle_toggle_cooldown = maxf(0.0, _vehicle_toggle_cooldown - delta)

	var locked_now: bool = is_input_locked()
	var tab_down: bool = false
	var char_toggle_down: bool = false
	var vehicle_down: bool = false
	if not locked_now:
		tab_down = _is_tab_pressed()
		char_toggle_down = _is_character_toggle_pressed()
		vehicle_down = _is_vehicle_key_pressed()

	# [C] live character toggle between "protagonist" (Streetwear) and "freya" (V9)
	if char_toggle_down and not _char_toggle_was_down:
		toggle_character()
	_char_toggle_was_down = char_toggle_down

	# Tab character switching works both on foot and seated in a vehicle
	if tab_down and not _tab_was_down:
		cycle_character()
	_tab_was_down = tab_down

	# F key: Enter/exit nearby vehicle, or trigger punch when on foot away from vehicles
	var vehicle_just_pressed: bool = vehicle_down and not _vehicle_was_down
	_vehicle_was_down = vehicle_down
	if vehicle_just_pressed:
		if _vehicle_toggle_cooldown <= 0.0 and is_driving():
			exit_vehicle()
			return
		elif not is_driving():
			var nearby: Node3D = get_nearby_driveable_vehicle() if _vehicle_toggle_cooldown <= 0.0 else null
			if nearby != null and enter_vehicle(nearby):
				return
			trigger_punch()

	# Seated Driving Update
	if is_driving():
		_update_driving_state(delta)
		return

	# Grounded & Air Locomotion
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
	if _interact_timer > 0.0:
		_interact_timer = maxf(0.0, _interact_timer - delta)
	if _punch_combo_timer > 0.0:
		_punch_combo_timer = maxf(0.0, _punch_combo_timer - delta)
	if _punch_step_timer > 0.0:
		_punch_step_timer = maxf(0.0, _punch_step_timer - delta)

	var move_input: Vector2 = Vector2.ZERO
	var wants_sprint: bool = false
	var crouch_down: bool = false
	var jump_down: bool = false
	var interact_down: bool = false
	var punch_key_down: bool = false

	if not locked_now:
		move_input = _read_move_vector()
		wants_sprint = _is_sprint_pressed()
		crouch_down = _is_crouch_pressed()
		jump_down = _is_jump_pressed()
		interact_down = _is_interact_pressed()
		punch_key_down = _is_punch_key_pressed()

	# Edge-triggered Interact (E)
	if interact_down and not _interact_was_down and grounded:
		trigger_interact()
	_interact_was_down = interact_down

	# Edge-triggered Punch (J key)
	if punch_key_down and not _punch_key_was_down:
		trigger_punch()
	_punch_key_was_down = punch_key_down

	# Camera-relative wish direction
	var yaw_basis := Basis(Vector3.UP, _cam_yaw)
	var wish_dir: Vector3 = yaw_basis * Vector3(move_input.x, 0.0, move_input.y)
	if wish_dir.length_squared() > 1.0:
		wish_dir = wish_dir.normalized()

	# Edge-triggered Sprint-Slide (C / Ctrl while running)
	var crouch_just_pressed: bool = crouch_down and not _crouch_was_down
	_crouch_was_down = crouch_down

	var current_planar_speed: float = get_planar_speed()
	if (
		crouch_just_pressed
		and grounded
		and not _is_sliding
		and _roll_timer <= 0.0
		and _slide_cooldown_timer <= 0.0
		and (wants_sprint or current_planar_speed >= slide_min_trigger_speed)
		and current_planar_speed >= slide_min_trigger_speed
	):
		_start_slide(wish_dir)

	# Edge-triggered Jump (cancels slide/roll cleanly)
	if jump_down and not _jump_was_down:
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
	_jump_was_down = jump_down

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and not _jump_pending_impulse and _has_standing_headroom():
		_is_sliding = false
		_is_crouching = false
		_slide_timer = 0.0
		_roll_timer = 0.0
		_interact_timer = 0.0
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

	# Determine Strafe mode (RMB held while moving laterally on ground)
	var is_strafing: bool = (
		grounded
		and _rmb_orbiting
		and not _is_sliding
		and not _is_crouching
		and _roll_timer <= 0.0
		and absf(move_input.x) > 0.25
	)
	_strafe_dir = clampf(move_input.x, -1.0, 1.0) if is_strafing else 0.0

	# Update Roll vs Slide vs Normal Movement
	if _roll_timer > 0.0:
		_roll_timer = maxf(0.0, _roll_timer - delta)
		var roll_speed: float = lerpf(walk_speed * 0.85, roll_forward_speed, _roll_timer / maxf(roll_duration, 0.01))
		velocity.x = _roll_direction.x * roll_speed
		velocity.z = _roll_direction.z * roll_speed
		rotation.y = lerp_angle(rotation.y, atan2(_roll_direction.x, _roll_direction.z), clampf(14.0 * delta, 0.0, 1.0))
	elif _is_sliding:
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
		elif is_strafing:
			target_speed = strafe_speed
		elif wants_sprint:
			target_speed = sprint_speed

		var accel_rate: float = acceleration if grounded else air_acceleration
		if wish_dir.length_squared() > 0.0001:
			velocity.x = move_toward(velocity.x, wish_dir.x * target_speed, accel_rate * delta)
			velocity.z = move_toward(velocity.z, wish_dir.z * target_speed, accel_rate * delta)
			if is_strafing:
				var cam_forward_yaw: float = _cam_yaw + PI
				rotation.y = lerp_angle(rotation.y, cam_forward_yaw, clampf(rotation_speed * 1.2 * delta, 0.0, 1.0))
			else:
				var target_yaw: float = atan2(wish_dir.x, wish_dir.z)
				rotation.y = lerp_angle(rotation.y, target_yaw, clampf(rotation_speed * delta, 0.0, 1.0))
		else:
			var decel: float = friction if grounded else (air_acceleration * 0.45)
			velocity.x = move_toward(velocity.x, 0.0, decel * delta)
			velocity.z = move_toward(velocity.z, 0.0, decel * delta)
			if grounded and _rmb_orbiting:
				var cam_forward_yaw: float = _cam_yaw + PI
				rotation.y = lerp_angle(rotation.y, cam_forward_yaw, clampf(rotation_speed * 0.85 * delta, 0.0, 1.0))

	# Subtle forward step-in momentum during punch strike
	if _punch_step_timer > 0.0 and grounded and not _is_sliding and _roll_timer <= 0.0:
		var step_ratio: float = _punch_step_timer / maxf(punch_step_duration, 0.01)
		var step_v: float = _punch_step_vel_mag * step_ratio
		var fwd_proj: float = velocity.x * _punch_step_dir.x + velocity.z * _punch_step_dir.z
		if fwd_proj < step_v:
			velocity.x = lerpf(velocity.x, _punch_step_dir.x * step_v, clampf(16.0 * delta, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, _punch_step_dir.z * step_v, clampf(16.0 * delta, 0.0, 1.0))

	# Smoothly adjust collision capsule height for slide / roll / crouch / standing
	var desired_capsule_h: float = standing_capsule_height
	if _is_sliding or _roll_timer > 0.0:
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
	_record_building_wall_collisions()

	# Periodically probe indoor ceiling & sync V4EnterableInteriors state
	_indoor_probe_cooldown -= delta
	if _indoor_probe_cooldown <= 0.0:
		_indoor_probe_cooldown = 0.12
		_sync_interior_context()

	# Landing detection -> Standard Land vs Expressive Landing Roll
	var now_grounded: bool = is_on_floor()
	if now_grounded and not _was_on_floor:
		var landing_planar: float = get_planar_speed()
		var should_roll: bool = (
			(_peak_fall_speed >= roll_min_fall_speed and landing_planar >= 1.2)
			or (_peak_fall_speed >= 4.2 and landing_planar >= sprint_speed * 0.72)
		)
		if should_roll:
			_roll_timer = roll_duration
			_land_timer = 0.0
			var horiz := Vector3(velocity.x, 0.0, velocity.z)
			_roll_direction = horiz.normalized() if horiz.length_squared() > 0.01 else Vector3(sin(rotation.y), 0.0, cos(rotation.y)).normalized()
		else:
			_land_timer = land_duration
		if is_instance_valid(animation_driver):
			animation_driver.notify_landed(_peak_fall_speed)
		_peak_fall_speed = 0.0

	var yaw_delta: float = angle_difference(_prev_yaw, rotation.y)
	var turn_rate: float = yaw_delta / maxf(delta, 0.0001)
	_turn_in_place_rate = turn_rate
	_prev_yaw = rotation.y

	var planar_speed: float = get_planar_speed()
	var next_state: String = _resolve_locomotion_state(now_grounded, planar_speed, wants_sprint, is_strafing)
	_set_locomotion_state(next_state)

	var forward_accel: float = (planar_speed - _prev_planar_speed) / maxf(delta, 0.0001)
	_prev_planar_speed = planar_speed
	var cam_look_offset: float = angle_difference(rotation.y, _cam_yaw + PI)
	if absf(cam_look_offset) > 1.35:
		cam_look_offset = 0.0

	if is_instance_valid(animation_driver):
		var roll_prog: float = 1.0 - (_roll_timer / maxf(roll_duration, 0.01)) if _roll_timer > 0.0 else 0.0
		var interact_prog: float = 1.0 - (_interact_timer / maxf(interact_duration, 0.01)) if _interact_timer > 0.0 else 0.0
		animation_driver.set_v4_motion_params(roll_prog, interact_prog, _strafe_dir, 0.0)
		animation_driver.set_gta5_motion_context(velocity, cam_look_offset, forward_accel)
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
	if is_driving():
		return

	if not is_input_locked():
		var look_vec: Vector2 = _read_look_vector()
		if look_vec != Vector2.ZERO:
			_cam_yaw -= look_vec.x * keyboard_look_speed * delta
			_cam_pitch = clampf(
				_cam_pitch - look_vec.y * keyboard_look_speed * delta,
				deg_to_rad(min_pitch_deg),
				deg_to_rad(max_pitch_deg)
			)

	var indoors: bool = is_inside_interior()
	var target_cam_h: float = interior_camera_height if indoors else camera_height
	if _is_sliding or _roll_timer > 0.0:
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
		var desired_zoom: float = minf(_target_zoom, interior_zoom) if indoors else _target_zoom
		spring_arm.spring_length = lerpf(
			spring_arm.spring_length,
			desired_zoom,
			clampf(zoom_smooth_speed * delta, 0.0, 1.0)
		)

	if is_instance_valid(camera):
		var target_fov: float = base_fov
		if _locomotion_state == "slide" or _locomotion_state == "land_roll":
			target_fov = slide_fov
		elif _locomotion_state == "run":
			target_fov = sprint_fov
		elif _locomotion_state == "jog":
			target_fov = lerpf(base_fov, sprint_fov, 0.45)
		camera.fov = lerpf(camera.fov, target_fov, clampf(8.0 * delta, 0.0, 1.0))


# -----------------------------------------------------------------------------
# Building Wall Collision & Enterable Interior Helpers
# -----------------------------------------------------------------------------
func _record_building_wall_collisions() -> void:
	_is_touching_wall = false
	var count: int = get_slide_collision_count()
	for i: int in range(count):
		var col: KinematicCollision3D = get_slide_collision(i)
		if col == null:
			continue
		var n: Vector3 = col.get_normal()
		# Horizontal / steep surface normal (< 0.45 vertical) indicates a wall, not a floor
		if absf(n.y) < 0.45:
			var collider: Object = col.get_collider()
			_is_touching_wall = true
			_last_wall_normal = n
			_last_wall_collider = collider
			_wall_collision_count += 1
			wall_collided.emit(collider, n)
			# Cancel high-speed slide if slamming head-on into a building wall
			if _is_sliding and _slide_direction.dot(n) < -0.55:
				_is_sliding = false
				_slide_timer = 0.0
			break


func _sync_interior_context() -> void:
	var prev_indoors: bool = is_inside_interior()
	var prev_id: String = _current_interior_id

	# 1. Check sibling/tree V4EnterableInteriors manager if present
	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		var interiors_node: Node = _find_enterable_interiors_node(tree.current_scene)
		if interiors_node != null and interiors_node.has_method("is_player_inside_interior"):
			_inside_interior = bool(interiors_node.call("is_player_inside_interior"))
			if interiors_node.has_method("get_active_interior_id"):
				_current_interior_id = str(interiors_node.call("get_active_interior_id"))

	# 2. Upward raycast probe for physical walk-in CBD interiors (roof/ceiling above player)
	_indoor_ceiling_detected = _detect_indoor_ceiling()

	if prev_indoors != is_inside_interior() or prev_id != _current_interior_id:
		interior_state_changed.emit(is_inside_interior(), _current_interior_id)


func _detect_indoor_ceiling() -> bool:
	var world_3d: World3D = get_world_3d()
	if world_3d == null:
		return false
	var space_state: PhysicsDirectSpaceState3D = world_3d.direct_space_state
	if space_state == null:
		return false
	var ray_from: Vector3 = global_position + Vector3(0.0, standing_capsule_height, 0.0)
	var ray_to: Vector3 = global_position + Vector3(0.0, indoor_ceiling_probe_height, 0.0)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)
	query.exclude = [get_rid()]
	var hit: Dictionary = space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var hit_normal: Vector3 = hit.get("normal", Vector3.ZERO) as Vector3
	return hit_normal.y < -0.45


func _find_enterable_interiors_node(root_node: Node) -> Node:
	if root_node.has_method("is_player_inside_interior") and root_node.has_method("enter_interior_by_id"):
		return root_node
	for ch: Node in root_node.get_children():
		if ch.has_method("is_player_inside_interior") and ch.has_method("enter_interior_by_id"):
			return ch
	return null


# -----------------------------------------------------------------------------
# Seated Driving Sync
# -----------------------------------------------------------------------------
func _update_driving_state(delta: float) -> void:
	if not is_instance_valid(_current_vehicle):
		exit_vehicle()
		return
	_snap_to_driver_seat()
	_set_locomotion_state("driving")

	var steer: float = 0.0
	if _current_vehicle.has_method("get_steer_input"):
		steer = float(_current_vehicle.call("get_steer_input"))
	if is_instance_valid(animation_driver):
		animation_driver.set_v4_motion_params(0.0, 0.0, 0.0, steer)
		animation_driver.update_locomotion(delta, "driving", 0.0, 0.0, 0.0, walk_speed, sprint_speed)


func _snap_to_driver_seat() -> void:
	if not is_instance_valid(_current_vehicle):
		return
	if _current_vehicle.has_method("get_driver_seat_global_transform"):
		global_transform = _current_vehicle.call("get_driver_seat_global_transform") as Transform3D
	else:
		global_transform = _current_vehicle.global_transform


# -----------------------------------------------------------------------------
# Slide & Headroom Helpers
# -----------------------------------------------------------------------------
func _start_slide(wish_dir: Vector3) -> void:
	_is_sliding = true
	_is_crouching = false
	_slide_timer = slide_duration
	_slide_cooldown_timer = slide_cooldown
	_land_timer = 0.0
	_interact_timer = 0.0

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
# Internal State Resolution & Input Readers
# -----------------------------------------------------------------------------
func _resolve_locomotion_state(grounded: bool, planar_speed: float, wants_sprint: bool, is_strafing: bool) -> String:
	if is_driving():
		return "driving"
	if _jump_pending_impulse:
		return "jump_takeoff"
	if not grounded:
		return "jump"
	if _roll_timer > 0.0:
		return "land_roll"
	if _is_sliding:
		return "slide"
	if is_punching():
		var pclip: String = animation_driver.get_active_punch_clip()
		if not pclip.is_empty():
			return pclip
	if _interact_timer > 0.0 and planar_speed < 0.45:
		return "interact"
	if _is_crouching:
		return "crouch_walk" if planar_speed >= 0.12 else "crouch"
	if _land_timer > 0.0 and planar_speed < walk_speed * 0.85:
		return "land"
	if is_strafing and planar_speed >= 0.12:
		return "strafe"
	if planar_speed >= 0.12:
		if planar_speed >= sprint_speed - 0.85 or (wants_sprint and planar_speed >= jog_speed + 0.65):
			return "run"
		if planar_speed >= walk_speed + 0.65:
			return "jog"
		return "walk"
	if absf(_turn_in_place_rate) > 1.2:
		return "turn_left" if _turn_in_place_rate > 0.0 else "turn_right"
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
	return Input.is_physical_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_CTRL)


func _is_character_toggle_pressed() -> bool:
	return Input.is_physical_key_pressed(KEY_C) or Input.is_key_pressed(KEY_C)


func _is_jump_pressed() -> bool:
	if InputMap.has_action(&"p1_jump") and Input.is_action_pressed(&"p1_jump"):
		return true
	return Input.is_physical_key_pressed(KEY_SPACE)


func _is_tab_pressed() -> bool:
	if InputMap.has_action(&"p1_switch_character") and Input.is_action_pressed(&"p1_switch_character"):
		return true
	return Input.is_physical_key_pressed(KEY_TAB)


func _is_interact_pressed() -> bool:
	if InputMap.has_action(&"p1_interact") and Input.is_action_pressed(&"p1_interact"):
		return true
	return Input.is_physical_key_pressed(KEY_E)


func _is_vehicle_key_pressed() -> bool:
	if InputMap.has_action(&"p1_enter_vehicle") and Input.is_action_pressed(&"p1_enter_vehicle"):
		return true
	return Input.is_physical_key_pressed(KEY_F)


func _is_punch_key_pressed() -> bool:
	if InputMap.has_action(&"p1_punch") and Input.is_action_pressed(&"p1_punch"):
		return true
	return Input.is_physical_key_pressed(KEY_J)
