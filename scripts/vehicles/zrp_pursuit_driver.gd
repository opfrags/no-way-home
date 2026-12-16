extends Node
class_name ZRPPursuitDriver
## =============================================================================
## No Way Home — ZRPPursuitDriver (P3-07)
## High-speed Zimbabwe Republic Police (ZRP) patrol van pursuit AI that
## intercepts player vehicles, executes PIT maneuvers at Heat >= 3, and
## dispatches ZRPRoadblockController checkpoints across Harare arterials.
## =============================================================================

enum PursuitState {
	PATROL,
	INTERCEPT,
	PIT_APPROACH,
	PIT_EXECUTE,
	RECOVERING,
	STANDBY,
}

signal state_changed(new_state: PursuitState)
signal target_acquired(target: Node3D)
signal target_lost()
signal pit_maneuver_started(target: Node3D, side: int)
signal pit_maneuver_completed(target: Node3D)
signal roadblock_requested(heat_level: int, target_position: Vector3)

const COLOR_ZRP_BLUE := Color(0.10, 0.35, 1.0, 1.0)
const COLOR_ZRP_RED := Color(1.0, 0.12, 0.12, 1.0)

@export var vehicle_path: NodePath
@export var heat_manager_path: NodePath
@export var roadblock_controller_path: NodePath
@export var siren_light_path: NodePath
@export var ai_enabled: bool = true

@export_group("Patrol Route (Heat 0)")
@export var patrol_waypoints: Array[Vector3] = []
@export var patrol_speed_kmh: float = 48.0
@export var patrol_reach_radius: float = 5.0

@export_group("High-Speed Pursuit")
@export var pursuit_base_speed_kmh: float = 115.0
@export var pursuit_max_speed_kmh: float = 148.0
@export var catchup_boost_distance: float = 35.0
@export var catchup_engine_multiplier: float = 1.35
@export var max_intercept_lead_seconds: float = 1.4
@export var pursuit_vision_range: float = 85.0
@export var steer_response: float = 6.5
@export var default_max_engine_force: float = 3400.0
@export var default_max_brake_force: float = 110.0
@export var default_max_steer_angle: float = 0.50

@export_group("PIT Maneuver (Heat >= 3)")
@export var pit_min_heat_level: int = 3
@export var pit_trigger_distance: float = 12.0
@export var pit_min_target_speed_kmh: float = 25.0
@export var pit_lateral_offset: float = 2.15
@export var pit_rear_offset: float = 1.65
@export var pit_execute_duration: float = 1.15
@export var pit_cooldown_seconds: float = 8.5
@export var pit_contact_distance: float = 3.6
@export var pit_spin_impulse: float = 16.0

@export_group("Roadblock Dispatch")
@export var roadblock_min_heat_level: int = 3
@export var roadblock_call_cooldown: float = 25.0

@export_group("Siren & Recovery")
@export var siren_flash_interval: float = 0.28
@export var stuck_speed_threshold_kmh: float = 2.5
@export var stuck_timeout_seconds: float = 2.6
@export var recovery_reverse_seconds: float = 1.4

var state: PursuitState = PursuitState.STANDBY
var current_heat_level: int = 0
var sirens_active: bool = false
var has_target_los: bool = false
var last_known_target_pos: Vector3 = Vector3.ZERO

var _vehicle: VehicleBody3D = null
var _heat_manager: ZRPHeatManager = null
var _roadblock_controller: ZRPRoadblockController = null
var _siren_light: OmniLight3D = null
var _target: Node3D = null
var _patrol_index: int = 0

var _pit_side: int = 1
var _pit_execute_timer: float = 0.0
var _pit_cooldown_timer: float = 0.0
var _pit_impulse_applied: bool = false
var _roadblock_cooldown_timer: float = 0.0
var _siren_timer: float = 0.0
var _siren_toggle: bool = false
var _stuck_timer: float = 0.0
var _recovery_timer: float = 0.0
var _recovery_steer_sign: float = 1.0


func _ready() -> void:
	add_to_group("zrp_pursuit_drivers")
	# Run after HarareVehicle._physics_process so pursuit AI overrides idle braking.
	process_physics_priority = 10
	_resolve_vehicle()
	_resolve_heat_manager()
	_resolve_roadblock_controller()
	_resolve_siren_light()
	_update_state_from_heat()


func _exit_tree() -> void:
	has_target_los = false
	_sync_police_los()


func _physics_process(delta: float) -> void:
	if _vehicle == null or not is_instance_valid(_vehicle):
		_resolve_vehicle()
		if _vehicle == null:
			return

	# Yield if a player enters/hijacks the ZRP patrol van.
	if _vehicle is HarareVehicle and (_vehicle as HarareVehicle).driver != null:
		sirens_active = false
		_update_siren_visuals(delta)
		_set_state(PursuitState.STANDBY)
		return

	if not ai_enabled:
		_apply_vehicle_controls(0.0, 0.0, _get_max_brake_force() * 0.5, delta)
		_set_state(PursuitState.STANDBY)
		return

	if _pit_cooldown_timer > 0.0:
		_pit_cooldown_timer = maxf(0.0, _pit_cooldown_timer - delta)
	if _roadblock_cooldown_timer > 0.0:
		_roadblock_cooldown_timer = maxf(0.0, _roadblock_cooldown_timer - delta)

	_update_target_tracking()
	sirens_active = current_heat_level > 0 and state != PursuitState.PATROL and state != PursuitState.STANDBY
	_update_siren_visuals(delta)

	match state:
		PursuitState.STANDBY:
			_apply_vehicle_controls(0.0, 0.0, _get_max_brake_force() * 0.5, delta)
		PursuitState.PATROL:
			_process_patrol(delta)
		PursuitState.INTERCEPT:
			_process_intercept(delta)
		PursuitState.PIT_APPROACH:
			_process_pit_approach(delta)
		PursuitState.PIT_EXECUTE:
			_process_pit_execute(delta)
		PursuitState.RECOVERING:
			_process_recovery(delta)


func bind_heat_manager(manager: ZRPHeatManager) -> void:
	if _heat_manager == manager:
		return
	if _heat_manager != null and _heat_manager.heat_level_changed.is_connected(_on_heat_level_changed):
		_heat_manager.heat_level_changed.disconnect(_on_heat_level_changed)
	_heat_manager = manager
	if _heat_manager != null:
		current_heat_level = _heat_manager.heat_level
		if not _heat_manager.heat_level_changed.is_connected(_on_heat_level_changed):
			_heat_manager.heat_level_changed.connect(_on_heat_level_changed)
		_update_state_from_heat()


func bind_roadblock_controller(controller: ZRPRoadblockController) -> void:
	_roadblock_controller = controller


func call_roadblock() -> bool:
	if current_heat_level < roadblock_min_heat_level:
		return false
	if _roadblock_cooldown_timer > 0.0:
		return false

	if _roadblock_controller == null or not is_instance_valid(_roadblock_controller):
		_resolve_roadblock_controller()

	var target_pos := _target.global_position if (_target != null and is_instance_valid(_target)) else last_known_target_pos
	_roadblock_cooldown_timer = roadblock_call_cooldown

	if _roadblock_controller != null:
		if not _roadblock_controller.is_active:
			_roadblock_controller.activate_roadblocks()

	roadblock_requested.emit(current_heat_level, target_pos)
	return true


func get_speed_kmh() -> float:
	if _vehicle == null:
		return 0.0
	return _vehicle.linear_velocity.length() * 3.6


func get_pursuit_top_speed_kmh() -> float:
	var heat_t := clampf(float(maxi(current_heat_level - 1, 0)) / 4.0, 0.0, 1.0)
	return lerpf(pursuit_base_speed_kmh, pursuit_max_speed_kmh, heat_t)


func get_state_name() -> String:
	match state:
		PursuitState.PATROL:
			return "PATROL"
		PursuitState.INTERCEPT:
			return "INTERCEPT"
		PursuitState.PIT_APPROACH:
			return "PIT_APPROACH"
		PursuitState.PIT_EXECUTE:
			return "PIT_EXECUTE"
		PursuitState.RECOVERING:
			return "RECOVERING"
		PursuitState.STANDBY:
			return "STANDBY"
	return "UNKNOWN"


func _on_heat_level_changed(new_level: int) -> void:
	current_heat_level = clampi(new_level, 0, 5)
	_update_state_from_heat()
	if current_heat_level >= roadblock_min_heat_level and _target != null:
		call_roadblock()


func _update_state_from_heat() -> void:
	if current_heat_level <= 0:
		has_target_los = false
		_sync_police_los()
		if not patrol_waypoints.is_empty():
			_set_state(PursuitState.PATROL)
		else:
			_set_state(PursuitState.STANDBY)
	elif state == PursuitState.PATROL or state == PursuitState.STANDBY:
		_set_state(PursuitState.INTERCEPT)


func _update_target_tracking() -> void:
	var prev_target := _target
	_target = _find_pursuit_target()

	var prev_los := has_target_los
	has_target_los = false

	if _target != null and current_heat_level > 0:
		var dist := _vehicle.global_position.distance_to(_target.global_position)
		if dist <= pursuit_vision_range + float(current_heat_level) * 10.0:
			has_target_los = _check_line_of_sight(_target)
			if has_target_los:
				last_known_target_pos = _target.global_position

	if _target != prev_target and _target != null and current_heat_level > 0:
		target_acquired.emit(_target)
	if has_target_los != prev_los:
		_sync_police_los()
		if not has_target_los:
			target_lost.emit()


func _process_patrol(delta: float) -> void:
	if patrol_waypoints.is_empty():
		_apply_vehicle_controls(0.0, 0.0, _get_max_brake_force() * 0.5, delta)
		_set_state(PursuitState.STANDBY)
		return

	var wp := patrol_waypoints[_patrol_index]
	var to_wp := wp - _vehicle.global_position
	to_wp.y = 0.0
	if to_wp.length() <= patrol_reach_radius:
		_patrol_index = (_patrol_index + 1) % patrol_waypoints.size()
		wp = patrol_waypoints[_patrol_index]
		to_wp = wp - _vehicle.global_position
		to_wp.y = 0.0

	var dir := to_wp.normalized() if to_wp.length_squared() > 0.001 else _get_forward_dir()
	var steer := _compute_steer_angle(dir)
	var throttle := 0.55 if get_speed_kmh() < patrol_speed_kmh else 0.0
	_apply_vehicle_controls(throttle, steer, 0.0, delta)


func _process_intercept(delta: float) -> void:
	if current_heat_level <= 0:
		_update_state_from_heat()
		return

	var aim_pos := last_known_target_pos
	var target_vel := Vector3.ZERO
	var target_is_vehicle := false

	if _target != null and is_instance_valid(_target):
		if has_target_los or current_heat_level >= 3:
			last_known_target_pos = _target.global_position
		target_vel = _get_node_velocity(_target)
		target_is_vehicle = _target is VehicleBody3D
		var dist := _vehicle.global_position.distance_to(_target.global_position)
		var lead_time := clampf(dist / maxf(get_speed_kmh() / 3.6, 15.0), 0.1, max_intercept_lead_seconds)
		aim_pos = _target.global_position + target_vel * lead_time

		# Dispatch roadblocks automatically when Heat >= 3 and target is actively fleeing.
		if current_heat_level >= roadblock_min_heat_level and _roadblock_cooldown_timer <= 0.0:
			call_roadblock()

		# Transition to PIT maneuver when Heat >= 3 and closing on a moving player vehicle.
		var target_speed_kmh := target_vel.length() * 3.6
		if current_heat_level >= pit_min_heat_level and target_is_vehicle and _pit_cooldown_timer <= 0.0:
			if dist <= pit_trigger_distance and target_speed_kmh >= pit_min_target_speed_kmh:
				_begin_pit_approach(_target)
				return

	_drive_toward_point(aim_pos, get_pursuit_top_speed_kmh(), delta, true)


func _begin_pit_approach(target_vehicle: Node3D) -> void:
	var target_fwd := _get_node_forward(target_vehicle)
	var target_right := Vector3(-target_fwd.z, 0.0, target_fwd.x)
	var rel := _vehicle.global_position - target_vehicle.global_position
	_pit_side = 1 if rel.dot(target_right) >= 0.0 else -1
	_pit_impulse_applied = false
	_set_state(PursuitState.PIT_APPROACH)


func _process_pit_approach(delta: float) -> void:
	if current_heat_level < pit_min_heat_level or _target == null or not is_instance_valid(_target) or not (_target is VehicleBody3D):
		_set_state(PursuitState.INTERCEPT)
		return

	var target_fwd := _get_node_forward(_target)
	var target_right := Vector3(-target_fwd.z, 0.0, target_fwd.x)
	var target_vel := _get_node_velocity(_target)
	var target_speed_kmh := target_vel.length() * 3.6

	var dist := _vehicle.global_position.distance_to(_target.global_position)
	if dist > pit_trigger_distance * 1.75 or target_speed_kmh < pit_min_target_speed_kmh * 0.6:
		_set_state(PursuitState.INTERCEPT)
		return

	# Aim for the target's rear quarter panel on the chosen flank.
	var rear_quarter_pos := (
		_target.global_position
		- target_fwd * pit_rear_offset
		+ target_right * (pit_lateral_offset * float(_pit_side))
		+ target_vel * 0.25
	)

	var rel := _vehicle.global_position - _target.global_position
	var long_offset := rel.dot(target_fwd)
	var lat_offset := absf(rel.dot(target_right))

	# Once aligned beside the rear quarter, snap inward to execute the PIT.
	if long_offset <= 0.6 and long_offset >= -4.2 and lat_offset <= pit_lateral_offset + 1.4:
		_pit_execute_timer = pit_execute_duration
		_pit_impulse_applied = false
		_set_state(PursuitState.PIT_EXECUTE)
		pit_maneuver_started.emit(_target, _pit_side)
		return

	_drive_toward_point(rear_quarter_pos, maxf(target_speed_kmh + 18.0, get_pursuit_top_speed_kmh()), delta, true)


func _process_pit_execute(delta: float) -> void:
	_pit_execute_timer -= delta
	if _target == null or not is_instance_valid(_target) or _pit_execute_timer <= 0.0:
		_finish_pit_maneuver()
		return

	var target_fwd := _get_node_forward(_target)
	var target_right := Vector3(-target_fwd.z, 0.0, target_fwd.x)
	var rear_bumper_center := _target.global_position - target_fwd * (pit_rear_offset * 0.8)

	# Steer aggressively into the target's rear quarter to break rear-axle traction.
	var to_quarter := rear_bumper_center - _vehicle.global_position
	to_quarter.y = 0.0
	var desired_dir := to_quarter.normalized() if to_quarter.length_squared() > 0.001 else _get_forward_dir()
	var steer := _compute_steer_angle(desired_dir)
	var inward_bias := -float(_pit_side) * _get_max_steer_angle() * 0.45
	var final_steer := clampf(steer + inward_bias, -_get_max_steer_angle(), _get_max_steer_angle())

	_apply_vehicle_controls(1.0, final_steer, 0.0, delta, 1.15)

	# Apply an arcade-realistic rear-quarter spin impulse upon close contact.
	if not _pit_impulse_applied and _target is RigidBody3D:
		var dist := _vehicle.global_position.distance_to(_target.global_position)
		if dist <= pit_contact_distance:
			var rb := _target as RigidBody3D
			var push_dir := (-target_right * float(_pit_side)).normalized()
			var contact_offset := -target_fwd * 1.9
			rb.apply_impulse(push_dir * pit_spin_impulse * rb.mass * 0.05, contact_offset)
			_pit_impulse_applied = true
			_finish_pit_maneuver()


func _finish_pit_maneuver() -> void:
	_pit_cooldown_timer = pit_cooldown_seconds
	var completed_target := _target
	_set_state(PursuitState.INTERCEPT)
	if completed_target != null and is_instance_valid(completed_target):
		pit_maneuver_completed.emit(completed_target)


func _process_recovery(delta: float) -> void:
	_recovery_timer -= delta
	var reverse_steer := _recovery_steer_sign * _get_max_steer_angle() * 0.85
	_apply_vehicle_controls(-0.75, reverse_steer, 0.0, delta)
	if _recovery_timer <= 0.0:
		_set_state(PursuitState.INTERCEPT if current_heat_level > 0 else PursuitState.PATROL)


func _drive_toward_point(target_pos: Vector3, max_speed_kmh: float, delta: float, allow_catchup: bool) -> void:
	var to_target := target_pos - _vehicle.global_position
	to_target.y = 0.0
	var dist := to_target.length()
	var desired_dir := to_target.normalized() if dist > 0.05 else _get_forward_dir()
	var steer := _compute_steer_angle(desired_dir)

	var turn_ratio := clampf(absf(steer) / maxf(0.01, _get_max_steer_angle()), 0.0, 1.0)
	var target_speed := lerpf(max_speed_kmh, max_speed_kmh * 0.45, turn_ratio * 0.7)
	var current_speed := get_speed_kmh()

	var engine_mult := 1.0
	if allow_catchup and dist >= catchup_boost_distance:
		engine_mult = catchup_engine_multiplier

	var throttle := 0.0
	var brake_force := 0.0
	if current_speed < target_speed:
		throttle = clampf((target_speed - current_speed) * 0.08 + 0.35, 0.35, 1.0)
	elif current_speed > target_speed + 12.0:
		brake_force = _get_max_brake_force() * 0.45

	_apply_vehicle_controls(throttle, steer, brake_force, delta, engine_mult)

	# Detect if patrol van is wedged against a barrier or building.
	if current_speed < stuck_speed_threshold_kmh and throttle > 0.2:
		_stuck_timer += delta
		if _stuck_timer >= stuck_timeout_seconds:
			_stuck_timer = 0.0
			_recovery_timer = recovery_reverse_seconds
			_recovery_steer_sign = -1.0 if steer >= 0.0 else 1.0
			_set_state(PursuitState.RECOVERING)
	else:
		_stuck_timer = maxf(0.0, _stuck_timer - delta * 2.0)


func _find_pursuit_target() -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null

	var nearest: Node3D = null
	var nearest_dist := INF

	# Prioritize player-occupied HarareVehicles for vehicle pursuit and PIT maneuvers.
	for node in tree.get_nodes_in_group("vehicles"):
		if node is HarareVehicle and node != _vehicle:
			var hv := node as HarareVehicle
			if hv.driver != null:
				var d := _vehicle.global_position.distance_to(hv.global_position)
				if d < nearest_dist:
					nearest_dist = d
					nearest = hv

	if nearest != null:
		return nearest

	# Fall back to player nodes (checking if they are driving a HarareVehicle).
	for group_name in ["player", "players"]:
		for node in tree.get_nodes_in_group(group_name):
			if not (node is Node3D):
				continue
			var candidate := node as Node3D
			var parent_veh := candidate.get_parent() as VehicleBody3D
			var target_node: Node3D = parent_veh if (parent_veh != null and parent_veh != _vehicle) else candidate
			var d := _vehicle.global_position.distance_to(target_node.global_position)
			if d < nearest_dist:
				nearest_dist = d
				nearest = target_node

	return nearest


func _check_line_of_sight(target: Node3D) -> bool:
	if _vehicle == null or _vehicle.get_world_3d() == null:
		return false
	var space := _vehicle.get_world_3d().direct_space_state
	if space == null:
		return false

	var origin := _vehicle.global_position + Vector3.UP * 1.5
	var target_pos := target.global_position + Vector3.UP * 1.1
	var query := PhysicsRayQueryParameters3D.create(origin, target_pos)
	query.exclude = [_vehicle.get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return true
	var collider = hit.get("collider")
	return collider == target or (collider is Node and target.is_ancestor_of(collider))


func _sync_police_los() -> void:
	if _heat_manager == null:
		return
	var any_los := false
	var tree := get_tree()
	if tree != null:
		for node in tree.get_nodes_in_group("zrp_pursuit_drivers"):
			if node is ZRPPursuitDriver and (node as ZRPPursuitDriver).has_target_los:
				any_los = true
				break
		if not any_los:
			for node in tree.get_nodes_in_group("zrp_officers"):
				if node is ZRPPatrolAI and (node as ZRPPatrolAI).state != ZRPPatrolAI.State.DEAD and (node as ZRPPatrolAI).has_player_los:
					any_los = true
					break
	_heat_manager.in_police_los = any_los


func _update_siren_visuals(delta: float) -> void:
	if _siren_light == null or not is_instance_valid(_siren_light):
		return
	_siren_light.visible = sirens_active
	if not sirens_active:
		return
	_siren_timer -= delta
	if _siren_timer <= 0.0:
		_siren_timer = maxf(0.1, siren_flash_interval)
		_siren_toggle = not _siren_toggle
		_siren_light.light_color = COLOR_ZRP_BLUE if _siren_toggle else COLOR_ZRP_RED


func _compute_steer_angle(desired_dir: Vector3) -> float:
	var forward := _get_forward_dir()
	var signed_angle := forward.signed_angle_to(desired_dir, Vector3.UP)
	return clampf(signed_angle, -_get_max_steer_angle(), _get_max_steer_angle())


func _apply_vehicle_controls(throttle: float, target_steer: float, brake_force: float, delta: float, engine_mult: float = 1.0) -> void:
	_vehicle.steering = move_toward(_vehicle.steering, target_steer, steer_response * delta)
	_vehicle.engine_force = throttle * _get_max_engine_force() * engine_mult
	_vehicle.brake = brake_force


func _get_forward_dir() -> Vector3:
	return _get_node_forward(_vehicle)


func _get_node_forward(node: Node3D) -> Vector3:
	var fwd := node.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		return Vector3.BACK
	return fwd.normalized()


func _get_node_velocity(node: Node3D) -> Vector3:
	if node is RigidBody3D:
		return (node as RigidBody3D).linear_velocity
	if node is CharacterBody3D:
		return (node as CharacterBody3D).velocity
	return Vector3.ZERO


func _get_max_engine_force() -> float:
	if _vehicle is HarareVehicle:
		return (_vehicle as HarareVehicle).max_engine_force
	return default_max_engine_force


func _get_max_brake_force() -> float:
	if _vehicle is HarareVehicle:
		return (_vehicle as HarareVehicle).max_brake_force
	return default_max_brake_force


func _get_max_steer_angle() -> float:
	if _vehicle is HarareVehicle:
		return (_vehicle as HarareVehicle).max_steer_angle
	return default_max_steer_angle


func _resolve_vehicle() -> void:
	if not vehicle_path.is_empty():
		_vehicle = get_node_or_null(vehicle_path) as VehicleBody3D
	if _vehicle == null and get_parent() is VehicleBody3D:
		_vehicle = get_parent() as VehicleBody3D


func _resolve_heat_manager() -> void:
	if not heat_manager_path.is_empty():
		var explicit := get_node_or_null(heat_manager_path) as ZRPHeatManager
		if explicit != null:
			bind_heat_manager(explicit)
			return
	var tree := get_tree()
	if tree == null:
		return
	var tagged := tree.get_first_node_in_group("zrp_heat_manager")
	if tagged is ZRPHeatManager:
		bind_heat_manager(tagged as ZRPHeatManager)
		return
	var found := _find_node_of_type(tree.root, ZRPHeatManager) as ZRPHeatManager
	if found != null:
		bind_heat_manager(found)


func _resolve_roadblock_controller() -> void:
	if not roadblock_controller_path.is_empty():
		var explicit := get_node_or_null(roadblock_controller_path) as ZRPRoadblockController
		if explicit != null:
			_roadblock_controller = explicit
			return
	var tree := get_tree()
	if tree == null:
		return
	var tagged := tree.get_first_node_in_group("zrp_roadblock_controller")
	if tagged is ZRPRoadblockController:
		_roadblock_controller = tagged as ZRPRoadblockController
		return
	_roadblock_controller = _find_node_of_type(tree.root, ZRPRoadblockController) as ZRPRoadblockController


func _resolve_siren_light() -> void:
	if not siren_light_path.is_empty():
		_siren_light = get_node_or_null(siren_light_path) as OmniLight3D
	elif _vehicle != null:
		_siren_light = _vehicle.get_node_or_null("SirenLight") as OmniLight3D


func _find_node_of_type(root: Node, target_type: Variant) -> Node:
	if is_instance_of(root, target_type):
		return root
	for child in root.get_children():
		var res := _find_node_of_type(child, target_type)
		if res != null:
			return res
	return null


func _set_state(new_state: PursuitState) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(state)
