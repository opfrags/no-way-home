extends CharacterBody3D
class_name PartnerCompanionAI
## =============================================================================
## No Way Home — PartnerCompanionAI (SYS-05)
## AI for inactive crew members (Munashe, Tariro, Gary) during solo play:
## follows the active player, boards the passenger seat of HarareVehicle,
## takes cover during combat, and revives a downed player via HealthComponent.
## =============================================================================

signal state_changed(new_state: int)
signal boarded_vehicle(vehicle: HarareVehicle, seat: String)
signal exited_vehicle(vehicle: HarareVehicle)
signal revive_started(target: Node3D)
signal revive_completed(target: Node3D)

enum State {
	FOLLOW,
	BOARDING_VEHICLE,
	IN_VEHICLE,
	IN_COVER,
	REVIVING,
	INACTIVE_PLAYER_CONTROLLED,
}

@export_enum("munashe", "tariro", "gary") var character_id: String = "tariro"
@export var active_player_path: NodePath
@export var character_switcher_path: NodePath
@export var follow_speed: float = 4.2
@export var sprint_speed: float = 6.2
@export var turn_speed: float = 9.0
@export var follow_stop_distance: float = 3.2
@export var sprint_catchup_distance: float = 8.5
@export var teleport_leash_distance: float = 42.0
@export var vehicle_board_distance: float = 3.0
@export var passenger_seat_offset: Vector3 = Vector3(0.65, 0.8, 0.25)
@export var cover_search_radius: float = 16.0
@export var combat_cooldown_seconds: float = 7.5
@export var revive_range: float = 2.1
@export var revive_duration: float = 2.6
@export var revive_restore_fraction: float = 0.45

var state: int = State.FOLLOW
var current_vehicle: HarareVehicle = null
var is_ai_enabled: bool = true

var _player: Node3D = null
var _player_health: HealthComponent = null
var _switcher: CharacterSwitcher = null
var _weapon: WeaponController = null
var _collision: CollisionShape3D = null
var _combat_timer: float = 0.0
var _threat_origin: Vector3 = Vector3.ZERO
var _cover_position: Vector3 = Vector3.ZERO
var _has_cover_position: bool = false
var _revive_timer: float = 0.0
var _target_vehicle: HarareVehicle = null
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)


func _ready() -> void:
	add_to_group("companions")
	_weapon = get_node_or_null("WeaponController") as WeaponController
	_collision = get_node_or_null("CollisionShape3D") as CollisionShape3D
	_resolve_references()
	_connect_weapon_signals()


func _physics_process(delta: float) -> void:
	if not is_ai_enabled or state == State.INACTIVE_PLAYER_CONTROLLED:
		return

	if _player == null or not is_instance_valid(_player):
		_resolve_active_player()
		if _player == null:
			return

	if _combat_timer > 0.0:
		_combat_timer = maxf(0.0, _combat_timer - delta)

	if state == State.IN_VEHICLE:
		_process_in_vehicle()
		return

	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	if _should_revive_player():
		if state != State.REVIVING:
			_revive_timer = 0.0
			_set_state(State.REVIVING)
			revive_started.emit(_player)
		_process_reviving(delta)
		move_and_slide()
		return

	var player_vehicle := _find_player_vehicle()
	if player_vehicle != null and player_vehicle.passenger == null:
		_target_vehicle = player_vehicle
		_set_state(State.BOARDING_VEHICLE)
		_process_boarding_vehicle(delta)
		move_and_slide()
		return

	if _combat_timer > 0.0:
		if state != State.IN_COVER:
			_cover_position = _find_cover_position()
			_has_cover_position = true
			_set_state(State.IN_COVER)
		_process_cover(delta)
	else:
		_has_cover_position = false
		_set_state(State.FOLLOW)
		_process_follow(delta)

	move_and_slide()


func set_active_player(player_node: Node3D) -> void:
	if _player == player_node:
		return
	if _player_health != null and _player_health.downed.is_connected(_on_player_downed):
		_player_health.downed.disconnect(_on_player_downed)
	_player = player_node
	_player_health = null
	if _player != null:
		_player_health = _player.get_node_or_null("HealthComponent") as HealthComponent
		if _player_health != null and not _player_health.downed.is_connected(_on_player_downed):
			_player_health.downed.connect(_on_player_downed)


func board_vehicle(vehicle: HarareVehicle) -> bool:
	if vehicle == null or current_vehicle != null:
		return false
	if vehicle.driver == null or vehicle.passenger != null:
		return false
	var seat := vehicle.enter_vehicle(self)
	if seat != "passenger":
		if seat != "":
			vehicle.exit_vehicle(self)
		return false

	current_vehicle = vehicle
	_target_vehicle = null
	velocity = Vector3.ZERO
	if _collision != null:
		_collision.disabled = true
	if not vehicle.occupant_exited.is_connected(_on_vehicle_occupant_exited):
		vehicle.occupant_exited.connect(_on_vehicle_occupant_exited)
	_set_state(State.IN_VEHICLE)
	boarded_vehicle.emit(vehicle, seat)
	return true


func leave_vehicle() -> void:
	if current_vehicle == null:
		return
	var vehicle := current_vehicle
	current_vehicle = null
	if vehicle.occupant_exited.is_connected(_on_vehicle_occupant_exited):
		vehicle.occupant_exited.disconnect(_on_vehicle_occupant_exited)
	var exit_pos := vehicle.exit_vehicle(self)
	global_position = exit_pos
	if _collision != null:
		_collision.disabled = false
	_set_state(State.FOLLOW)
	exited_vehicle.emit(vehicle)


func notify_combat(threat_origin: Vector3, noise_radius: float = 50.0) -> void:
	if not is_ai_enabled:
		return
	if global_position.distance_to(threat_origin) <= maxf(noise_radius, 35.0):
		_threat_origin = threat_origin
		_combat_timer = combat_cooldown_seconds


func _process_follow(delta: float) -> void:
	var dist := global_position.distance_to(_player.global_position)
	if dist > teleport_leash_distance:
		global_position = _player.global_position - _player.global_transform.basis.z * follow_stop_distance
		velocity = Vector3.ZERO
		return
	if dist <= follow_stop_distance:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
		return

	var speed := sprint_speed if dist >= sprint_catchup_distance else follow_speed
	_move_towards(_player.global_position, speed, follow_stop_distance, delta)


func _process_boarding_vehicle(delta: float) -> void:
	if _target_vehicle == null or not is_instance_valid(_target_vehicle) or _target_vehicle.driver != _player:
		_target_vehicle = null
		_set_state(State.FOLLOW)
		return

	var door_pos := _target_vehicle.global_position + _target_vehicle.global_transform.basis * Vector3(1.8, 0.0, 0.0)
	var dist := global_position.distance_to(door_pos)
	if dist <= vehicle_board_distance:
		board_vehicle(_target_vehicle)
		return
	_move_towards(door_pos, sprint_speed, vehicle_board_distance * 0.75, delta)


func _process_in_vehicle() -> void:
	if current_vehicle == null or not is_instance_valid(current_vehicle):
		current_vehicle = null
		if _collision != null:
			_collision.disabled = false
		_set_state(State.FOLLOW)
		return
	if current_vehicle.driver == null:
		leave_vehicle()
		return
	global_transform = current_vehicle.global_transform.translated_local(passenger_seat_offset)


func _process_cover(delta: float) -> void:
	if not _has_cover_position:
		_cover_position = _find_cover_position()
		_has_cover_position = true

	var arrived := _move_towards(_cover_position, sprint_speed, 0.95, delta)
	if arrived:
		var look_dir := _threat_origin - global_position
		look_dir.y = 0.0
		if look_dir.length_squared() > 0.01:
			_face_direction(look_dir.normalized(), delta)


func _process_reviving(delta: float) -> void:
	if not _should_revive_player():
		_revive_timer = 0.0
		_set_state(State.FOLLOW)
		return

	var dist := global_position.distance_to(_player.global_position)
	if dist > revive_range:
		_move_towards(_player.global_position, sprint_speed, revive_range * 0.8, delta)
		return

	velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	_face_direction(to_player.normalized(), delta)

	_revive_timer += delta
	if _revive_timer >= revive_duration:
		_revive_timer = 0.0
		if _player_health != null and _player_health.is_downed:
			_player_health.revive(revive_restore_fraction)
			revive_completed.emit(_player)
		_set_state(State.FOLLOW)


func _should_revive_player() -> bool:
	if _player == null or _player_health == null:
		return false
	return _player_health.is_downed


func _find_player_vehicle() -> HarareVehicle:
	var tree := get_tree()
	if tree == null or _player == null:
		return null
	for node in tree.get_nodes_in_group("vehicles"):
		if node is HarareVehicle and (node as HarareVehicle).driver == _player:
			return node as HarareVehicle
	return null


func _find_cover_position() -> Vector3:
	var tree := get_tree()
	if tree != null:
		var best_pos := Vector3.ZERO
		var best_score := -INF
		for node in tree.get_nodes_in_group("cover_points"):
			if not (node is Node3D):
				continue
			var pos := (node as Node3D).global_position
			var dist_self := global_position.distance_to(pos)
			if dist_self > cover_search_radius:
				continue
			var dist_threat := pos.distance_to(_threat_origin)
			var score := dist_threat - dist_self * 0.65
			if score > best_score:
				best_score = score
				best_pos = pos
		if best_score > -INF:
			return best_pos

	var away := global_position - _threat_origin
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = -_player.global_transform.basis.z
	var side := away.normalized().cross(Vector3.UP)
	return _player.global_position + (away.normalized() * 3.5 + side * 2.5)


func _on_player_downed(_actor: Node) -> void:
	if not is_ai_enabled:
		return
	if state == State.IN_VEHICLE:
		leave_vehicle()
	_revive_timer = 0.0
	_set_state(State.REVIVING)
	revive_started.emit(_player)


func _on_vehicle_occupant_exited(actor: Node, seat: String) -> void:
	if seat == "driver" and actor == _player and current_vehicle != null:
		leave_vehicle()


func _on_active_character_changed(active_id: String) -> void:
	_update_ai_control_mode(active_id, _switcher != null and _switcher.is_coop_active, _switcher.p2_character if _switcher != null else "")


func _on_coop_mode_changed(is_coop: bool, p1_id: String, p2_id: String) -> void:
	_update_ai_control_mode(p1_id, is_coop, p2_id)


func _update_ai_control_mode(p1_id: String, is_coop: bool, p2_id: String) -> void:
	var controlled_by_human := (character_id == p1_id) or (is_coop and character_id == p2_id)
	is_ai_enabled = not controlled_by_human
	if controlled_by_human:
		_set_state(State.INACTIVE_PLAYER_CONTROLLED)
	elif state == State.INACTIVE_PLAYER_CONTROLLED:
		_set_state(State.FOLLOW)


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


func _resolve_references() -> void:
	if not active_player_path.is_empty():
		var explicit_player := get_node_or_null(active_player_path) as Node3D
		if explicit_player != null:
			set_active_player(explicit_player)
	else:
		_resolve_active_player()

	if not character_switcher_path.is_empty():
		_switcher = get_node_or_null(character_switcher_path) as CharacterSwitcher
	if _switcher != null:
		if not _switcher.active_character_changed.is_connected(_on_active_character_changed):
			_switcher.active_character_changed.connect(_on_active_character_changed)
		if not _switcher.coop_mode_changed.is_connected(_on_coop_mode_changed):
			_switcher.coop_mode_changed.connect(_on_coop_mode_changed)
		_update_ai_control_mode(_switcher.p1_character, _switcher.is_coop_active, _switcher.p2_character)


func _resolve_active_player() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group("player"):
		if node is Node3D and node != self:
			set_active_player(node as Node3D)
			return


func _connect_weapon_signals() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group("weapons"):
		if node is WeaponController and node != _weapon:
			if not (node as WeaponController).shot_fired.is_connected(notify_combat):
				(node as WeaponController).shot_fired.connect(notify_combat)
	if not tree.node_added.is_connected(_on_tree_node_added):
		tree.node_added.connect(_on_tree_node_added)


func _on_tree_node_added(node: Node) -> void:
	if node is WeaponController and node != _weapon:
		if not (node as WeaponController).shot_fired.is_connected(notify_combat):
			(node as WeaponController).shot_fired.connect(notify_combat)
