extends CharacterBody3D
class_name ZRPPatrolAI
## =============================================================================
## No Way Home — ZRPPatrolAI (SYS-05)
## Zimbabwe Republic Police officer AI driven by ZRPHeatManager (0-5 stars):
## patrols, investigates gunshot noise, chases/engages players, and coordinates
## ZRPHeatManager.in_police_los across active officers.
## =============================================================================

signal state_changed(new_state: int)
signal target_spotted(target: Node3D)
signal target_lost()

enum State {
	PATROL,
	INVESTIGATE,
	CHASE,
	ENGAGE,
	DEAD,
}

@export var heat_manager_path: NodePath
@export var patrol_points: Array[Vector3] = []
@export var patrol_speed: float = 2.0
@export var investigate_speed: float = 3.2
@export var chase_speed: float = 4.9
@export var turn_speed: float = 8.5
@export var vision_range: float = 38.0
@export var vision_half_angle_deg: float = 65.0
@export var engage_range: float = 24.0
@export var eye_height: float = 1.55
@export var investigate_duration: float = 8.0
@export var fire_cooldown: float = 0.85

var state: int = State.PATROL
var has_player_los: bool = false
var current_heat_level: int = 0
var last_known_target_pos: Vector3 = Vector3.ZERO

var _heat_manager: ZRPHeatManager = null
var _weapon: WeaponController = null
var _health: HealthComponent = null
var _target_player: Node3D = null
var _patrol_index: int = 0
var _investigate_timer: float = 0.0
var _fire_timer: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)


func _ready() -> void:
	add_to_group("zrp_officers")
	add_to_group("enemies")
	_weapon = get_node_or_null("WeaponController") as WeaponController
	_health = get_node_or_null("HealthComponent") as HealthComponent
	if _health != null and not _health.died.is_connected(_on_died):
		_health.died.connect(_on_died)
	_resolve_heat_manager()
	_connect_weapon_signals()


func _exit_tree() -> void:
	has_player_los = false
	_sync_global_police_los()


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return

	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	if _fire_timer > 0.0:
		_fire_timer -= delta

	_update_perception()

	match state:
		State.PATROL:
			_process_patrol(delta)
		State.INVESTIGATE:
			_process_investigate(delta)
		State.CHASE:
			_process_chase(delta)
		State.ENGAGE:
			_process_engage(delta)

	move_and_slide()


func set_heat_manager(manager: ZRPHeatManager) -> void:
	if _heat_manager == manager:
		return
	if _heat_manager != null and _heat_manager.heat_level_changed.is_connected(_on_heat_level_changed):
		_heat_manager.heat_level_changed.disconnect(_on_heat_level_changed)
	_heat_manager = manager
	if _heat_manager != null:
		current_heat_level = _heat_manager.heat_level
		if not _heat_manager.heat_level_changed.is_connected(_on_heat_level_changed):
			_heat_manager.heat_level_changed.connect(_on_heat_level_changed)


func on_gunshot_heard(origin: Vector3, noise_radius: float) -> void:
	if state == State.DEAD:
		return
	if _weapon != null and origin.distance_to(global_position) < 1.25:
		return
	if global_position.distance_to(origin) <= noise_radius:
		last_known_target_pos = origin
		_investigate_timer = investigate_duration
		if current_heat_level <= 0 and _heat_manager != null:
			_heat_manager.report_offense(1)
		if state == State.PATROL or state == State.INVESTIGATE:
			_set_state(State.INVESTIGATE)


func _on_heat_level_changed(new_level: int) -> void:
	current_heat_level = clampi(new_level, 0, 5)
	if state == State.DEAD:
		return
	if current_heat_level <= 0:
		has_player_los = false
		_sync_global_police_los()
		_set_state(State.PATROL)
	elif _target_player != null:
		last_known_target_pos = _target_player.global_position
		if current_heat_level >= 2:
			_set_state(State.CHASE)
		elif state == State.PATROL:
			_investigate_timer = investigate_duration
			_set_state(State.INVESTIGATE)


func _update_perception() -> void:
	_target_player = _find_nearest_player()
	var prev_los := has_player_los
	has_player_los = false

	if _target_player != null and current_heat_level > 0:
		var dist := global_position.distance_to(_target_player.global_position)
		var effective_vision := vision_range + float(current_heat_level) * 4.0
		if dist <= effective_vision and _has_line_of_sight(_target_player):
			has_player_los = true
			last_known_target_pos = _target_player.global_position

	if has_player_los != prev_los:
		_sync_global_police_los()
		if has_player_los:
			target_spotted.emit(_target_player)
		else:
			target_lost.emit()

	if current_heat_level <= 0:
		return

	if has_player_los and _target_player != null:
		var dist_to_target := global_position.distance_to(_target_player.global_position)
		if current_heat_level >= 2 and dist_to_target <= engage_range:
			_set_state(State.ENGAGE)
		else:
			_set_state(State.CHASE)
	elif state == State.ENGAGE:
		_set_state(State.CHASE)


func _process_patrol(delta: float) -> void:
	if patrol_points.is_empty():
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
		return

	var target := patrol_points[_patrol_index]
	if _move_towards(target, patrol_speed, 0.9, delta):
		_patrol_index = (_patrol_index + 1) % patrol_points.size()


func _process_investigate(delta: float) -> void:
	_investigate_timer -= delta
	var arrived := _move_towards(last_known_target_pos, investigate_speed, 1.4, delta)
	if arrived:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
	if _investigate_timer <= 0.0:
		_set_state(State.PATROL)


func _process_chase(delta: float) -> void:
	if current_heat_level <= 0:
		_set_state(State.PATROL)
		return

	var speed := chase_speed + float(maxi(0, current_heat_level - 1)) * 0.35
	var arrived := _move_towards(last_known_target_pos, speed, 1.6, delta)
	if arrived and not has_player_los:
		_investigate_timer = investigate_duration * 0.75
		_set_state(State.INVESTIGATE)


func _process_engage(delta: float) -> void:
	if _target_player == null or current_heat_level < 2:
		_set_state(State.CHASE if current_heat_level > 0 else State.PATROL)
		return

	var to_target := _target_player.global_position - global_position
	to_target.y = 0.0
	_face_direction(to_target.normalized(), delta)

	var dist := to_target.length()
	if dist > engage_range * 1.15:
		_set_state(State.CHASE)
		return
	if dist < engage_range * 0.45:
		var back_dir := -to_target.normalized()
		velocity.x = back_dir.x * (patrol_speed * 0.8)
		velocity.z = back_dir.z * (patrol_speed * 0.8)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)

	if has_player_los and _fire_timer <= 0.0:
		_fire_at_target(_target_player)


func _fire_at_target(target: Node3D) -> void:
	var heat_rate_scale := clampf(1.0 - float(current_heat_level - 2) * 0.14, 0.45, 1.0)
	_fire_timer = fire_cooldown * heat_rate_scale

	var muzzle := global_position + Vector3.UP * eye_height
	var aim_point := target.global_position + Vector3.UP * 1.1
	var aim_dir := (aim_point - muzzle).normalized()

	if _weapon != null:
		if _weapon.mag_ammo <= 0:
			_weapon.reload()
			return
		_weapon.fire(muzzle, aim_dir)
		return

	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var query := PhysicsRayQueryParameters3D.create(muzzle, muzzle + aim_dir * engage_range)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		var collider = hit.get("collider")
		if collider != null and collider.has_node("HealthComponent"):
			var target_health := collider.get_node("HealthComponent") as HealthComponent
			if target_health != null:
				target_health.apply_damage(10.0 + float(current_heat_level) * 2.0)


func _has_line_of_sight(target: Node3D) -> bool:
	var origin := global_position + Vector3.UP * eye_height
	var target_pos := target.global_position + Vector3.UP * 1.1
	var to_target := target_pos - origin
	var horiz := Vector3(to_target.x, 0.0, to_target.z)
	if horiz.length_squared() > 0.01 and current_heat_level < 3:
		var forward := global_transform.basis.z
		forward.y = 0.0
		if forward.length_squared() > 0.001:
			var angle_deg := rad_to_deg(forward.normalized().angle_to(horiz.normalized()))
			if angle_deg > vision_half_angle_deg and horiz.length() > 6.0:
				return false

	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	var query := PhysicsRayQueryParameters3D.create(origin, target_pos)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return true
	var collider = hit.get("collider")
	return collider == target or (collider is Node and target.is_ancestor_of(collider))


func _sync_global_police_los() -> void:
	if _heat_manager == null:
		return
	var any_los := false
	var tree := get_tree()
	if tree != null:
		for node in tree.get_nodes_in_group("zrp_officers"):
			if node is ZRPPatrolAI and (node as ZRPPatrolAI).state != State.DEAD and (node as ZRPPatrolAI).has_player_los:
				any_los = true
				break
	_heat_manager.in_police_los = any_los


func _find_nearest_player() -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null
	var nearest: Node3D = null
	var nearest_dist := INF
	for group_name in ["player", "players"]:
		for node in tree.get_nodes_in_group(group_name):
			if not (node is Node3D):
				continue
			var candidate := node as Node3D
			var candidate_health := candidate.get_node_or_null("HealthComponent") as HealthComponent
			if candidate_health != null and candidate_health.health <= 0.0 and not candidate_health.is_downed:
				continue
			var d := global_position.distance_to(candidate.global_position)
			if d < nearest_dist:
				nearest_dist = d
				nearest = candidate
	return nearest


func _move_towards(target: Vector3, speed: float, stop_dist: float, delta: float) -> bool:
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length() <= stop_dist:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
		return true
	var dir := to_target.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	_face_direction(dir, delta)
	return false


func _face_direction(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.001:
		return
	var target_yaw := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))


func _set_state(new_state: int) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(state)


func _resolve_heat_manager() -> void:
	if not heat_manager_path.is_empty():
		var explicit := get_node_or_null(heat_manager_path) as ZRPHeatManager
		if explicit != null:
			set_heat_manager(explicit)
			return
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group("zrp_heat_manager"):
		if node is ZRPHeatManager:
			set_heat_manager(node as ZRPHeatManager)
			return
	var found := _find_first_heat_manager(tree.root)
	if found != null:
		set_heat_manager(found)


func _find_first_heat_manager(root: Node) -> ZRPHeatManager:
	if root is ZRPHeatManager:
		return root as ZRPHeatManager
	for child in root.get_children():
		var res := _find_first_heat_manager(child)
		if res != null:
			return res
	return null


func _connect_weapon_signals() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group("weapons"):
		if node is WeaponController and node != _weapon:
			if not (node as WeaponController).shot_fired.is_connected(on_gunshot_heard):
				(node as WeaponController).shot_fired.connect(on_gunshot_heard)
	if not tree.node_added.is_connected(_on_tree_node_added):
		tree.node_added.connect(_on_tree_node_added)


func _on_tree_node_added(node: Node) -> void:
	if node is WeaponController and node != _weapon:
		if not (node as WeaponController).shot_fired.is_connected(on_gunshot_heard):
			(node as WeaponController).shot_fired.connect(on_gunshot_heard)


func _on_died(_actor: Node) -> void:
	_set_state(State.DEAD)
	has_player_los = false
	_sync_global_police_los()
	velocity = Vector3.ZERO
	set_physics_process(false)
