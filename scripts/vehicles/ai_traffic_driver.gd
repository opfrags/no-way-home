extends Node
class_name AITrafficDriver
## =============================================================================
## No Way Home — AITrafficDriver (P3-07)
## Drives ambient Harare kombis and mushikashika sedans along waypoint loops,
## braking for TrafficRobotController red lights (including ZESA flashing-amber
## 4-way stops), players, and forward obstacles. Yields control if hijacked.
## =============================================================================

enum TrafficArchetype {
	KOMBI,
	MUSHIKASHIKA_SEDAN,
}

enum DriverState {
	IDLE,
	CRUISING,
	STOPPED_AT_ROBOT,
	ZESA_CAUTION_STOP,
	BRAKING_FOR_PLAYER,
	BRAKING_FOR_OBSTACLE,
	RECOVERING,
	YIELDED,
}

signal state_changed(new_state: DriverState)
signal waypoint_reached(waypoint_index: int, waypoint_pos: Vector3)
signal stopped_for_robot(robot: TrafficRobotController)
signal resumed_from_robot(robot: TrafficRobotController)
signal braked_for_player(player: Node3D)
signal hazard_cleared()
signal ai_control_yielded(driver_actor: Node3D)

@export var vehicle_path: NodePath
@export var archetype: TrafficArchetype = TrafficArchetype.KOMBI
@export var ai_enabled: bool = true

@export_group("Waypoint Loop")
@export var waypoints: Array[Vector3] = []
@export var waypoint_path_node: NodePath
@export var loop_waypoints: bool = true
@export var waypoint_reach_radius: float = 4.5

@export_group("Driving Profile")
@export var kombi_cruise_speed_kmh: float = 44.0
@export var sedan_cruise_speed_kmh: float = 56.0
@export var corner_min_speed_kmh: float = 18.0
@export var steer_response: float = 5.0
@export var throttle_gain: float = 0.08
@export var default_max_engine_force: float = 2600.0
@export var default_max_brake_force: float = 95.0
@export var default_max_steer_angle: float = 0.48

@export_group("Traffic Robot & Hazard Braking")
@export var robot_detection_range: float = 24.0
@export var robot_stop_distance: float = 9.5
@export var robot_forward_dot_threshold: float = 0.65
@export var zesa_stop_pause_seconds: float = 1.8
@export var player_brake_distance: float = 16.0
@export var emergency_brake_distance: float = 7.0
@export var lane_clearance_width: float = 3.2
@export var obstacle_ray_distance: float = 12.0

@export_group("Stuck Recovery")
@export var stuck_speed_threshold_kmh: float = 2.0
@export var stuck_timeout_seconds: float = 3.5
@export var recovery_reverse_seconds: float = 1.6

var state: DriverState = DriverState.IDLE
var current_waypoint_index: int = 0

var _vehicle: VehicleBody3D = null
var _robots_cache: Array[TrafficRobotController] = []
var _robot_cache_timer: float = 0.0
var _active_robot: TrafficRobotController = null
var _zesa_cleared_robot: TrafficRobotController = null
var _zesa_pause_timer: float = 0.0
var _active_player_hazard: Node3D = null
var _stuck_timer: float = 0.0
var _recovery_timer: float = 0.0
var _recovery_steer_sign: float = 1.0


func _ready() -> void:
	add_to_group("ai_traffic_drivers")
	# Run after HarareVehicle._physics_process so AI controls override idle braking.
	process_physics_priority = 10
	_resolve_vehicle()
	_load_waypoints_from_path_if_needed()
	_refresh_robot_cache()
	if ai_enabled and not waypoints.is_empty():
		_set_state(DriverState.CRUISING)


func _physics_process(delta: float) -> void:
	if _vehicle == null or not is_instance_valid(_vehicle):
		_resolve_vehicle()
		if _vehicle == null:
			return

	# Yield control cleanly if a player has entered/hijacked the vehicle.
	if _vehicle is HarareVehicle:
		var hv := _vehicle as HarareVehicle
		if hv.driver != null:
			if state != DriverState.YIELDED:
				_set_state(DriverState.YIELDED)
				ai_control_yielded.emit(hv.driver)
			return

	if not ai_enabled or waypoints.is_empty():
		_apply_vehicle_controls(0.0, 0.0, _get_max_brake_force() * 0.5, delta)
		_set_state(DriverState.IDLE)
		return

	_robot_cache_timer -= delta
	if _robot_cache_timer <= 0.0:
		_refresh_robot_cache()
		_robot_cache_timer = 2.5

	if state == DriverState.RECOVERING:
		_process_recovery(delta)
		return

	# 1. Highest priority: brake for players (on foot or in vehicles) in our path.
	var player_hazard := _detect_player_hazard()
	if player_hazard != null:
		var prev_player := _active_player_hazard
		_active_player_hazard = player_hazard
		_set_state(DriverState.BRAKING_FOR_PLAYER)
		if prev_player != player_hazard:
			braked_for_player.emit(player_hazard)
		var dist := _vehicle.global_position.distance_to(player_hazard.global_position)
		var brake_strength := _get_max_brake_force() if dist <= emergency_brake_distance else _get_max_brake_force() * 0.75
		_apply_vehicle_controls(0.0, 0.0, brake_strength, delta)
		_stuck_timer = 0.0
		return
	elif _active_player_hazard != null:
		_active_player_hazard = null
		hazard_cleared.emit()

	# 2. Second priority: obey Harare TrafficRobotController signals ahead.
	var robot_action := _evaluate_traffic_robots(delta)
	if robot_action == "stop_red":
		_set_state(DriverState.STOPPED_AT_ROBOT)
		_apply_vehicle_controls(0.0, 0.0, _get_max_brake_force() * 0.85, delta)
		_stuck_timer = 0.0
		return
	elif robot_action == "stop_zesa":
		_set_state(DriverState.ZESA_CAUTION_STOP)
		_apply_vehicle_controls(0.0, 0.0, _get_max_brake_force() * 0.75, delta)
		_stuck_timer = 0.0
		return

	# 3. Third priority: forward raycast obstacle avoidance (other traffic, barriers).
	if _detect_forward_obstacle():
		_set_state(DriverState.BRAKING_FOR_OBSTACLE)
		_apply_vehicle_controls(0.0, 0.0, _get_max_brake_force() * 0.8, delta)
		_stuck_timer = 0.0
		return

	# 4. Cruise along the waypoint loop.
	_set_state(DriverState.CRUISING)
	_process_waypoint_driving(delta)


func set_waypoints(points: Array[Vector3], should_loop: bool = true) -> void:
	waypoints = points.duplicate()
	loop_waypoints = should_loop
	current_waypoint_index = 0
	if ai_enabled and not waypoints.is_empty() and state == DriverState.IDLE:
		_set_state(DriverState.CRUISING)


func set_enabled(active: bool) -> void:
	ai_enabled = active
	if not ai_enabled:
		_set_state(DriverState.IDLE)
	elif not waypoints.is_empty():
		_set_state(DriverState.CRUISING)


func get_current_waypoint() -> Vector3:
	if waypoints.is_empty():
		return _vehicle.global_position if _vehicle != null else Vector3.ZERO
	current_waypoint_index = clampi(current_waypoint_index, 0, waypoints.size() - 1)
	return waypoints[current_waypoint_index]


func get_speed_kmh() -> float:
	if _vehicle == null:
		return 0.0
	return _vehicle.linear_velocity.length() * 3.6


func get_cruise_speed_kmh() -> float:
	var base := kombi_cruise_speed_kmh if archetype == TrafficArchetype.KOMBI else sedan_cruise_speed_kmh
	if _vehicle is HarareVehicle:
		return minf(base, (_vehicle as HarareVehicle).top_speed_kmh)
	return base


func get_state_name() -> String:
	match state:
		DriverState.IDLE:
			return "IDLE"
		DriverState.CRUISING:
			return "CRUISING"
		DriverState.STOPPED_AT_ROBOT:
			return "STOPPED_AT_ROBOT"
		DriverState.ZESA_CAUTION_STOP:
			return "ZESA_CAUTION_STOP"
		DriverState.BRAKING_FOR_PLAYER:
			return "BRAKING_FOR_PLAYER"
		DriverState.BRAKING_FOR_OBSTACLE:
			return "BRAKING_FOR_OBSTACLE"
		DriverState.RECOVERING:
			return "RECOVERING"
		DriverState.YIELDED:
			return "YIELDED"
	return "UNKNOWN"


func _process_waypoint_driving(delta: float) -> void:
	var target := get_current_waypoint()
	var to_target := target - _vehicle.global_position
	to_target.y = 0.0

	if to_target.length() <= waypoint_reach_radius:
		waypoint_reached.emit(current_waypoint_index, target)
		if current_waypoint_index + 1 < waypoints.size():
			current_waypoint_index += 1
		elif loop_waypoints:
			current_waypoint_index = 0
		else:
			_apply_vehicle_controls(0.0, 0.0, _get_max_brake_force() * 0.6, delta)
			_set_state(DriverState.IDLE)
			return
		target = get_current_waypoint()
		to_target = target - _vehicle.global_position
		to_target.y = 0.0

	var desired_dir := to_target.normalized() if to_target.length_squared() > 0.001 else _get_forward_dir()
	var steer_angle := _compute_steer_angle(desired_dir)

	# Slow down proportionally into sharp Harare intersections and corners.
	var turn_ratio := clampf(absf(steer_angle) / maxf(0.01, _get_max_steer_angle()), 0.0, 1.0)
	var target_speed_kmh := lerpf(get_cruise_speed_kmh(), corner_min_speed_kmh, turn_ratio * 0.75)

	# Approach cautiously if cleared through a ZESA flashing-amber intersection.
	if _zesa_cleared_robot != null and is_instance_valid(_zesa_cleared_robot):
		if _vehicle.global_position.distance_to(_zesa_cleared_robot.global_position) <= robot_detection_range:
			target_speed_kmh = minf(target_speed_kmh, 24.0)
		else:
			_zesa_cleared_robot = null

	var current_speed_kmh := get_speed_kmh()
	var speed_error := target_speed_kmh - current_speed_kmh
	var throttle := 0.0
	var brake_force := 0.0

	if speed_error > 1.5:
		throttle = clampf(speed_error * throttle_gain, 0.15, 1.0)
	elif speed_error < -4.0:
		brake_force = clampf(absf(speed_error) * 2.5, 8.0, _get_max_brake_force() * 0.6)

	_apply_vehicle_controls(throttle, steer_angle, brake_force, delta)

	# Monitor for stuck state while attempting to cruise.
	if current_speed_kmh < stuck_speed_threshold_kmh and throttle > 0.1:
		_stuck_timer += delta
		if _stuck_timer >= stuck_timeout_seconds:
			_stuck_timer = 0.0
			_recovery_timer = recovery_reverse_seconds
			_recovery_steer_sign = -1.0 if steer_angle >= 0.0 else 1.0
			_set_state(DriverState.RECOVERING)
	else:
		_stuck_timer = maxf(0.0, _stuck_timer - delta * 2.0)


func _process_recovery(delta: float) -> void:
	_recovery_timer -= delta
	var reverse_steer := _recovery_steer_sign * _get_max_steer_angle() * 0.75
	_apply_vehicle_controls(-0.55, reverse_steer, 0.0, delta)
	if _recovery_timer <= 0.0:
		_set_state(DriverState.CRUISING)


func _evaluate_traffic_robots(delta: float) -> String:
	var forward := _get_forward_dir()
	var travel_axis := "ns" if absf(forward.z) >= absf(forward.x) else "ew"

	var nearest_robot: TrafficRobotController = null
	var nearest_dist := INF

	for robot in _robots_cache:
		if robot == null or not is_instance_valid(robot):
			continue
		var to_robot := robot.global_position - _vehicle.global_position
		to_robot.y = 0.0
		var dist := to_robot.length()
		if dist > robot_detection_range or dist < 2.0:
			continue
		var dir := to_robot / dist
		if forward.dot(dir) < robot_forward_dot_threshold:
			continue
		if dist < nearest_dist:
			nearest_dist = dist
			nearest_robot = robot

	if nearest_robot == null:
		if _active_robot != null:
			var prev := _active_robot
			_active_robot = null
			_zesa_pause_timer = 0.0
			resumed_from_robot.emit(prev)
		return "proceed"

	# Handle ZESA flashing-amber outage as a cautious 4-way stop.
	if nearest_robot.is_zesa_outage():
		if _zesa_cleared_robot == nearest_robot:
			return "proceed"
		if nearest_dist <= robot_stop_distance + 2.5:
			if _active_robot != nearest_robot:
				_active_robot = nearest_robot
				_zesa_pause_timer = zesa_stop_pause_seconds
				stopped_for_robot.emit(nearest_robot)
			if get_speed_kmh() < 3.0:
				_zesa_pause_timer -= delta
			if _zesa_pause_timer <= 0.0:
				_zesa_cleared_robot = nearest_robot
				_active_robot = null
				resumed_from_robot.emit(nearest_robot)
				return "proceed"
			return "stop_zesa"
		return "proceed"

	# Standard GREEN / AMBER / RED check via TrafficRobotController.can_proceed().
	var can_go := nearest_robot.can_proceed(travel_axis)
	if not can_go and nearest_dist <= robot_stop_distance + clampf(get_speed_kmh() * 0.12, 0.0, 8.0):
		if _active_robot != nearest_robot:
			_active_robot = nearest_robot
			stopped_for_robot.emit(nearest_robot)
		return "stop_red"

	if _active_robot == nearest_robot and can_go:
		_active_robot = null
		resumed_from_robot.emit(nearest_robot)

	return "proceed"


func _detect_player_hazard() -> Node3D:
	var tree := get_tree()
	if tree == null or _vehicle == null:
		return null

	var forward := _get_forward_dir()
	var right := Vector3(-forward.z, 0.0, forward.x)
	var dynamic_range := player_brake_distance + clampf(get_speed_kmh() * 0.15, 0.0, 10.0)
	var half_width := lane_clearance_width * 0.5

	var candidates: Array[Node3D] = []
	for group_name in ["player", "players"]:
		for node in tree.get_nodes_in_group(group_name):
			if node is Node3D and node != _vehicle:
				candidates.append(node as Node3D)

	# Also check any player-driven HarareVehicle in the scene.
	for node in tree.get_nodes_in_group("vehicles"):
		if node is HarareVehicle and node != _vehicle and (node as HarareVehicle).driver != null:
			candidates.append(node as Node3D)

	var nearest_hazard: Node3D = null
	var nearest_forward := INF
	for candidate in candidates:
		if not is_instance_valid(candidate):
			continue
		var rel := candidate.global_position - _vehicle.global_position
		rel.y = 0.0
		var forward_dist := rel.dot(forward)
		if forward_dist <= 0.5 or forward_dist > dynamic_range:
			continue
		var lateral_dist := absf(rel.dot(right))
		if lateral_dist <= half_width and forward_dist < nearest_forward:
			nearest_forward = forward_dist
			nearest_hazard = candidate

	return nearest_hazard


func _detect_forward_obstacle() -> bool:
	if _vehicle == null or _vehicle.get_world_3d() == null:
		return false
	var space := _vehicle.get_world_3d().direct_space_state
	if space == null:
		return false

	var forward := _get_forward_dir()
	var origin := _vehicle.global_position + Vector3.UP * 0.85 + forward * 2.4
	var ray_len := obstacle_ray_distance + clampf(get_speed_kmh() * 0.1, 0.0, 6.0)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + forward * ray_len)
	query.exclude = [_vehicle.get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return false

	var collider = hit.get("collider")
	if collider == null:
		return false
	# Brake for other vehicles, pedestrians, ZRP officers, or roadblock barriers.
	if collider is VehicleBody3D or collider is CharacterBody3D:
		return true
	if collider is Node and ((collider as Node).is_in_group("zrp_roadblock") or (collider as Node).name.begins_with("Barrier")):
		return true
	return false


func _compute_steer_angle(desired_dir: Vector3) -> float:
	var forward := _get_forward_dir()
	var signed_angle := forward.signed_angle_to(desired_dir, Vector3.UP)
	return clampf(signed_angle, -_get_max_steer_angle(), _get_max_steer_angle())


func _apply_vehicle_controls(throttle: float, target_steer: float, brake_force: float, delta: float) -> void:
	_vehicle.steering = move_toward(_vehicle.steering, target_steer, steer_response * delta)
	_vehicle.engine_force = throttle * _get_max_engine_force()
	_vehicle.brake = brake_force


func _get_forward_dir() -> Vector3:
	var fwd := _vehicle.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		return Vector3.BACK
	return fwd.normalized()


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


func _load_waypoints_from_path_if_needed() -> void:
	if not waypoints.is_empty() or waypoint_path_node.is_empty():
		return
	var path_node := get_node_or_null(waypoint_path_node) as Path3D
	if path_node == null or path_node.curve == null:
		return
	var baked := path_node.curve.get_baked_points()
	var world_points: Array[Vector3] = []
	for pt in baked:
		world_points.append(path_node.to_global(pt))
	if not world_points.is_empty():
		waypoints = world_points


func _refresh_robot_cache() -> void:
	_robots_cache.clear()
	var tree := get_tree()
	if tree == null:
		return
	var seen := {}
	for node in tree.get_nodes_in_group("traffic_robots"):
		if node is TrafficRobotController:
			_robots_cache.append(node as TrafficRobotController)
			seen[node.get_instance_id()] = true
	_collect_robots_recursive(tree.root, seen)


func _collect_robots_recursive(node: Node, seen: Dictionary) -> void:
	if node is TrafficRobotController:
		var iid := node.get_instance_id()
		if not seen.has(iid):
			_robots_cache.append(node as TrafficRobotController)
			seen[iid] = true
	for child in node.get_children():
		_collect_robots_recursive(child, seen)


func _set_state(new_state: DriverState) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(state)
