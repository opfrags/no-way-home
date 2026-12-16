extends CharacterBody3D
class_name HararePedestrianAI
## =============================================================================
## No Way Home — HararePedestrianAI (SYS-05)
## Lightweight Harare street crowd AI with waypoint walking, vehicle avoidance,
## gunshot panic/flee reactions, and district-specific speed & density hooks.
## =============================================================================

signal state_changed(new_state: int)
signal panicked(threat_origin: Vector3)

enum State {
	IDLE,
	WALK,
	AVOID_VEHICLE,
	FLEE,
	DEAD,
}

## Harare district crowd pacing & spawn density multipliers.
const DISTRICT_PROFILES: Dictionary = {
	"cbd": {"walk_speed_mult": 1.15, "density_weight": 1.00, "alertness": 1.00},
	"mbare": {"walk_speed_mult": 1.10, "density_weight": 1.25, "alertness": 1.15},
	"kopje": {"walk_speed_mult": 1.05, "density_weight": 0.90, "alertness": 1.10},
	"avondale": {"walk_speed_mult": 0.95, "density_weight": 0.75, "alertness": 0.90},
	"borrowdale": {"walk_speed_mult": 0.85, "density_weight": 0.45, "alertness": 0.85},
	"highfield": {"walk_speed_mult": 1.00, "density_weight": 0.95, "alertness": 1.05},
	"epworth": {"walk_speed_mult": 1.00, "density_weight": 0.85, "alertness": 1.10},
}

@export var district_id: String = "cbd"
@export var base_walk_speed: float = 1.65
@export var flee_speed: float = 5.4
@export var turn_speed: float = 7.5
@export var waypoint_reach_distance: float = 0.85
@export var vehicle_avoid_distance: float = 6.5
@export var flee_duration: float = 9.0
@export var waypoints: Array[Vector3] = []
@export var loop_waypoints: bool = true

var state: int = State.WALK
var current_waypoint_index: int = 0
var walk_speed_multiplier: float = 1.0
var district_density_weight: float = 1.0
var alertness_multiplier: float = 1.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _flee_timer: float = 0.0
var _threat_origin: Vector3 = Vector3.ZERO
var _avoid_direction: Vector3 = Vector3.ZERO
var _idle_timer: float = 0.0
var _waypoint_direction: int = 1


func _ready() -> void:
	add_to_group("pedestrians")
	apply_district_profile(district_id)
	_connect_health_component()
	_connect_weapon_signals()
	if waypoints.is_empty():
		_set_state(State.IDLE)


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return

	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	match state:
		State.FLEE:
			_process_flee(delta)
		State.AVOID_VEHICLE:
			_process_avoid_vehicle(delta)
		State.WALK:
			if _detect_incoming_vehicle():
				_set_state(State.AVOID_VEHICLE)
				_process_avoid_vehicle(delta)
			else:
				_process_walk(delta)
		State.IDLE:
			if _detect_incoming_vehicle():
				_set_state(State.AVOID_VEHICLE)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
				if not waypoints.is_empty():
					_idle_timer -= delta
					if _idle_timer <= 0.0:
						_set_state(State.WALK)

	move_and_slide()


func apply_district_profile(district: String) -> Dictionary:
	district_id = district.to_lower()
	var profile: Dictionary = DISTRICT_PROFILES.get(district_id, DISTRICT_PROFILES["cbd"])
	walk_speed_multiplier = float(profile.get("walk_speed_mult", 1.0))
	district_density_weight = float(profile.get("density_weight", 1.0))
	alertness_multiplier = float(profile.get("alertness", 1.0))
	return profile


static func get_district_density(district: String) -> float:
	var profile: Dictionary = DISTRICT_PROFILES.get(district.to_lower(), DISTRICT_PROFILES["cbd"])
	return float(profile.get("density_weight", 1.0))


func set_waypoints(points: Array[Vector3]) -> void:
	waypoints = points
	current_waypoint_index = 0
	if state != State.FLEE and state != State.DEAD and not waypoints.is_empty():
		_set_state(State.WALK)


func notify_gunshot(origin: Vector3, noise_radius: float) -> void:
	if state == State.DEAD:
		return
	var effective_radius: float = noise_radius * alertness_multiplier
	if global_position.distance_to(origin) <= effective_radius:
		_threat_origin = origin
		_flee_timer = flee_duration
		_set_state(State.FLEE)
		panicked.emit(origin)


func register_weapon_controller(weapon: WeaponController) -> void:
	if weapon == null:
		return
	if not weapon.shot_fired.is_connected(notify_gunshot):
		weapon.shot_fired.connect(notify_gunshot)


func _process_walk(delta: float) -> void:
	if waypoints.is_empty():
		_set_state(State.IDLE)
		return

	var target: Vector3 = waypoints[current_waypoint_index]
	var to_target: Vector3 = target - global_position
	to_target.y = 0.0

	if to_target.length() <= waypoint_reach_distance:
		_advance_waypoint()
		return

	var move_dir: Vector3 = to_target.normalized()
	var speed: float = base_walk_speed * walk_speed_multiplier
	velocity.x = move_dir.x * speed
	velocity.z = move_dir.z * speed
	_face_direction(move_dir, delta)


func _process_avoid_vehicle(delta: float) -> void:
	if not _detect_incoming_vehicle():
		_set_state(State.WALK if not waypoints.is_empty() else State.IDLE)
		return

	var speed: float = base_walk_speed * walk_speed_multiplier * 1.65
	velocity.x = _avoid_direction.x * speed
	velocity.z = _avoid_direction.z * speed
	_face_direction(_avoid_direction, delta)


func _process_flee(delta: float) -> void:
	_flee_timer -= delta
	if _flee_timer <= 0.0:
		_set_state(State.WALK if not waypoints.is_empty() else State.IDLE)
		return

	var away: Vector3 = global_position - _threat_origin
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = -global_transform.basis.z
	away = away.normalized()

	if _detect_incoming_vehicle():
		away = (away + _avoid_direction * 0.85).normalized()

	velocity.x = away.x * flee_speed
	velocity.z = away.z * flee_speed
	_face_direction(away, delta)


func _detect_incoming_vehicle() -> bool:
	var tree := get_tree()
	if tree == null:
		return false

	var closest_dist: float = vehicle_avoid_distance
	var found := false
	var steer_away := Vector3.ZERO

	for node in tree.get_nodes_in_group("vehicles"):
		if not (node is Node3D):
			continue
		var vehicle := node as Node3D
		var offset: Vector3 = global_position - vehicle.global_position
		offset.y = 0.0
		var dist: float = offset.length()
		if dist > closest_dist or dist < 0.001:
			continue

		var is_moving_towards := true
		if vehicle is RigidBody3D:
			var vel: Vector3 = (vehicle as RigidBody3D).linear_velocity
			vel.y = 0.0
			if vel.length() > 1.2:
				is_moving_towards = vel.normalized().dot(offset.normalized()) > 0.15

		if is_moving_towards or dist < vehicle_avoid_distance * 0.45:
			closest_dist = dist
			found = true
			var side := offset.normalized().cross(Vector3.UP)
			steer_away = (offset.normalized() + side * 0.6).normalized()

	if found:
		_avoid_direction = steer_away
	return found


func _advance_waypoint() -> void:
	if waypoints.size() <= 1:
		_idle_timer = 1.5
		_set_state(State.IDLE)
		return

	if loop_waypoints:
		current_waypoint_index = (current_waypoint_index + 1) % waypoints.size()
	else:
		var next_idx := current_waypoint_index + _waypoint_direction
		if next_idx >= waypoints.size() or next_idx < 0:
			_waypoint_direction *= -1
			next_idx = clampi(current_waypoint_index + _waypoint_direction, 0, waypoints.size() - 1)
		current_waypoint_index = next_idx


func _face_direction(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.001:
		return
	var target_yaw: float = atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))


func _set_state(new_state: int) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(state)


func _connect_health_component() -> void:
	var health := get_node_or_null("HealthComponent") as HealthComponent
	if health != null and not health.died.is_connected(_on_died):
		health.died.connect(_on_died)


func _connect_weapon_signals() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group("weapons"):
		if node is WeaponController:
			register_weapon_controller(node as WeaponController)
	if not tree.node_added.is_connected(_on_tree_node_added):
		tree.node_added.connect(_on_tree_node_added)


func _on_tree_node_added(node: Node) -> void:
	if node is WeaponController:
		register_weapon_controller(node as WeaponController)


func _on_died(_actor: Node) -> void:
	_set_state(State.DEAD)
	velocity = Vector3.ZERO
	set_physics_process(false)
