extends CharacterBody3D
class_name BossEnforcerAI
## =============================================================================
## No Way Home — BossEnforcerAI (P3-04)
## Multi-phase syndicate boss and armored rival enforcer AI for Godot 4.3.
## Features:
## - 3-phase combat escalation (Tactical -> Aggressive -> Enraged)
## - Tactical cover-point scoring, movement, and peeking
## - Phase-scaled burst suppression fire (WeaponController or hitscan fallback)
## - Armored mitigation with Armor Break stagger & vulnerability window
## - Structured loot_dropped signal on defeat
## =============================================================================

signal phase_changed(new_phase: int, phase_name: String)
signal state_changed(new_state: int)
signal health_changed(current_health: float, max_health: float)
signal armor_damaged(current_armor: float, max_armor: float)
signal armor_broken(boss: BossEnforcerAI)
signal burst_suppression_started(target_pos: Vector3, rounds: int)
signal burst_suppression_finished()
signal loot_dropped(boss_id: String, drop_position: Vector3, loot_table: Array[Dictionary])
signal defeated(boss: BossEnforcerAI)

enum Phase {
	PHASE_1_TACTICAL = 1,
	PHASE_2_AGGRESSIVE = 2,
	PHASE_3_ENRAGED = 3,
}

enum State {
	IDLE,
	ADVANCE,
	SEEK_COVER,
	IN_COVER,
	BURST_SUPPRESS,
	RELOAD,
	ARMOR_BREAK_STUN,
	DEAD,
}

@export_group("Identity & Loot")
@export var boss_id: String = "syndicate_boss_01"
@export var boss_display_name: String = "Syndicate Armored Enforcer"
@export var is_boss_tier: bool = true
@export var loot_table: Array[Dictionary] = []

@export_group("Vitals & Armor")
@export var max_health: float = 450.0
@export var max_armor: float = 200.0
@export_range(0.0, 0.95, 0.05) var armor_damage_reduction: float = 0.65
@export var armor_break_stun_duration: float = 2.6
@export var armor_break_damage_multiplier: float = 1.35
@export_range(0.1, 0.95, 0.05) var phase2_health_ratio: float = 0.65
@export_range(0.05, 0.6, 0.05) var phase3_health_ratio: float = 0.30

@export_group("Movement & Cover")
@export var advance_speed: float = 3.4
@export var cover_sprint_speed: float = 5.2
@export var enraged_speed_multiplier: float = 1.25
@export var turn_speed: float = 7.5
@export var cover_points: Array[Vector3] = []
@export var cover_search_radius: float = 24.0
@export var cover_arrival_threshold: float = 1.15
@export var cover_hold_duration: float = 2.0

@export_group("Perception & Burst Suppression")
@export var detection_range: float = 44.0
@export var engage_range: float = 28.0
@export var preferred_combat_distance: float = 14.0
@export var eye_height: float = 1.7
@export var burst_rounds_phase1: int = 4
@export var burst_rounds_phase2: int = 6
@export var burst_rounds_phase3: int = 9
@export var burst_fire_interval: float = 0.14
@export var burst_cooldown: float = 2.3
@export var burst_spread_deg: float = 3.2
@export var bullet_damage: float = 18.0
@export var max_fire_range: float = 65.0
@export var mag_size: int = 30
@export var reload_duration: float = 1.8

var current_phase: int = Phase.PHASE_1_TACTICAL
var state: int = State.IDLE
var health: float = 450.0
var armor: float = 200.0
var armor_is_broken: bool = false
var current_ammo: int = 30
var has_target_los: bool = false
var last_known_target_pos: Vector3 = Vector3.ZERO

var _target: Node3D = null
var _active_cover_pos: Vector3 = Vector3.ZERO
var _has_cover_target: bool = false
var _cover_hold_timer: float = 0.0
var _burst_cooldown_timer: float = 0.0
var _burst_shot_timer: float = 0.0
var _burst_rounds_remaining: int = 0
var _reload_timer: float = 0.0
var _armor_stun_timer: float = 0.0
var _burst_target_pos: Vector3 = Vector3.ZERO
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

var _muzzle_point: Marker3D = null
var _weapon_node: Node = null
var _health_node: Node = null


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("syndicate_bosses")

	health = max_health
	armor = max_armor
	armor_is_broken = armor <= 0.0
	current_ammo = mag_size

	_muzzle_point = get_node_or_null("MuzzlePoint") as Marker3D
	_weapon_node = get_node_or_null("WeaponController")
	_health_node = get_node_or_null("HealthComponent")

	if _health_node != null and _health_node.has_signal("died"):
		if not _health_node.is_connected("died", _on_external_health_died):
			_health_node.connect("died", _on_external_health_died)

	if loot_table.is_empty():
		loot_table = _build_default_loot_table()


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return

	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	if _burst_cooldown_timer > 0.0:
		_burst_cooldown_timer = maxf(0.0, _burst_cooldown_timer - delta)

	if state == State.ARMOR_BREAK_STUN:
		_process_armor_break_stun(delta)
		move_and_slide()
		return

	_update_perception()

	match state:
		State.IDLE:
			_process_idle(delta)
		State.ADVANCE:
			_process_advance(delta)
		State.SEEK_COVER:
			_process_seek_cover(delta)
		State.IN_COVER:
			_process_in_cover(delta)
		State.BURST_SUPPRESS:
			_process_burst_suppression(delta)
		State.RELOAD:
			_process_reload(delta)

	move_and_slide()


func apply_damage(amount: float, hit_position: Vector3 = Vector3.ZERO) -> void:
	if state == State.DEAD or amount <= 0.0:
		return

	if hit_position != Vector3.ZERO and _target == null:
		last_known_target_pos = hit_position

	var remaining_damage := amount
	if armor > 0.0:
		var absorbed := minf(armor, remaining_damage * armor_damage_reduction)
		armor = maxf(0.0, armor - absorbed)
		remaining_damage -= absorbed
		armor_damaged.emit(armor, max_armor)

		if armor <= 0.0 and not armor_is_broken:
			_trigger_armor_break()
	elif state == State.ARMOR_BREAK_STUN:
		remaining_damage *= armor_break_damage_multiplier

	health = maxf(0.0, health - remaining_damage)
	health_changed.emit(health, max_health)

	if health <= 0.0:
		_handle_death()
		return

	_evaluate_phase_transition()

	if state == State.IDLE and _target != null:
		_set_state(State.ADVANCE)


func take_damage(amount: float) -> void:
	apply_damage(amount)


func set_target(target_node: Node3D) -> void:
	_target = target_node
	if _target != null and is_instance_valid(_target):
		last_known_target_pos = _target.global_position
		if state == State.IDLE:
			_set_state(State.ADVANCE)


func get_phase_name(phase: int = -1) -> String:
	var p := current_phase if phase < 0 else phase
	match p:
		Phase.PHASE_1_TACTICAL:
			return "Tactical"
		Phase.PHASE_2_AGGRESSIVE:
			return "Aggressive"
		Phase.PHASE_3_ENRAGED:
			return "Enraged"
	return "Unknown"


func _evaluate_phase_transition() -> void:
	if max_health <= 0.0:
		return
	var ratio := health / max_health
	var target_phase := current_phase

	if ratio <= phase3_health_ratio:
		target_phase = Phase.PHASE_3_ENRAGED
	elif ratio <= phase2_health_ratio:
		target_phase = Phase.PHASE_2_AGGRESSIVE

	if target_phase > current_phase:
		current_phase = target_phase
		phase_changed.emit(current_phase, get_phase_name(current_phase))
		_burst_cooldown_timer = minf(_burst_cooldown_timer, 0.5)


func _trigger_armor_break() -> void:
	armor_is_broken = true
	_armor_stun_timer = armor_break_stun_duration
	_burst_rounds_remaining = 0
	velocity.x = 0.0
	velocity.z = 0.0
	_set_state(State.ARMOR_BREAK_STUN)
	armor_broken.emit(self)


func _process_armor_break_stun(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
	_armor_stun_timer -= delta
	if _armor_stun_timer <= 0.0:
		if _try_assign_cover():
			_set_state(State.SEEK_COVER)
		elif _target != null and is_instance_valid(_target):
			_set_state(State.ADVANCE)
		else:
			_set_state(State.IDLE)


func _update_perception() -> void:
	if _target == null or not is_instance_valid(_target):
		_target = _find_nearest_player()

	has_target_los = false
	if _target == null or not is_instance_valid(_target):
		return

	var dist := global_position.distance_to(_target.global_position)
	if dist > detection_range:
		return

	if _has_line_of_sight_to(_target):
		has_target_los = true
		last_known_target_pos = _target.global_position


func _process_idle(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
	if _target != null and is_instance_valid(_target) and has_target_los:
		if current_phase == Phase.PHASE_1_TACTICAL and _try_assign_cover():
			_set_state(State.SEEK_COVER)
		else:
			_set_state(State.ADVANCE)


func _process_advance(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		_set_state(State.IDLE)
		return

	if current_ammo <= 0:
		_begin_reload()
		return

	var dist := global_position.distance_to(_target.global_position)
	var move_speed := advance_speed * (enraged_speed_multiplier if current_phase == Phase.PHASE_3_ENRAGED else 1.0)

	if has_target_los and dist <= engage_range and _burst_cooldown_timer <= 0.0:
		_start_burst_suppression()
		return

	if current_phase != Phase.PHASE_3_ENRAGED and has_target_los and dist <= engage_range:
		if _try_assign_cover():
			_set_state(State.SEEK_COVER)
			return

	var destination := _target.global_position if has_target_los else last_known_target_pos
	if dist > preferred_combat_distance or not has_target_los:
		_steer_towards(destination, move_speed, delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
		_face_point(destination, delta)


func _process_seek_cover(delta: float) -> void:
	if not _has_cover_target:
		_set_state(State.ADVANCE)
		return

	var flat_delta := _active_cover_pos - global_position
	flat_delta.y = 0.0
	if flat_delta.length() <= cover_arrival_threshold:
		velocity.x = 0.0
		velocity.z = 0.0
		_cover_hold_timer = _get_phase_cover_hold_duration()
		_set_state(State.IN_COVER)
		return

	var sprint_speed := cover_sprint_speed * (enraged_speed_multiplier if current_phase == Phase.PHASE_3_ENRAGED else 1.0)
	_steer_towards(_active_cover_pos, sprint_speed, delta)


func _process_in_cover(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)

	if _target != null and is_instance_valid(_target):
		_face_point(_target.global_position, delta)

	if current_ammo <= 0:
		_begin_reload()
		return

	_cover_hold_timer -= delta
	if _cover_hold_timer <= 0.0:
		if _target != null and is_instance_valid(_target):
			var dist := global_position.distance_to(_target.global_position)
			if dist <= engage_range and _burst_cooldown_timer <= 0.0:
				_start_burst_suppression()
			else:
				_set_state(State.ADVANCE)
		else:
			_set_state(State.IDLE)


func _start_burst_suppression() -> void:
	if current_ammo <= 0:
		_begin_reload()
		return

	var rounds := _get_phase_burst_rounds()
	_burst_rounds_remaining = mini(rounds, current_ammo)
	_burst_shot_timer = 0.0
	_burst_target_pos = _target.global_position if (_target != null and is_instance_valid(_target)) else last_known_target_pos
	velocity.x = 0.0
	velocity.z = 0.0
	_set_state(State.BURST_SUPPRESS)
	burst_suppression_started.emit(_burst_target_pos, _burst_rounds_remaining)


func _process_burst_suppression(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)

	if _target != null and is_instance_valid(_target) and has_target_los:
		_burst_target_pos = _target.global_position
	_face_point(_burst_target_pos, delta)

	_burst_shot_timer -= delta
	if _burst_shot_timer <= 0.0 and _burst_rounds_remaining > 0:
		_fire_suppression_round(_burst_target_pos)
		_burst_rounds_remaining -= 1
		current_ammo = maxi(0, current_ammo - 1)
		_burst_shot_timer = burst_fire_interval

	if _burst_rounds_remaining <= 0 or current_ammo <= 0:
		burst_suppression_finished.emit()
		_burst_cooldown_timer = _get_phase_burst_cooldown()
		if current_ammo <= 0:
			_begin_reload()
		elif current_phase != Phase.PHASE_3_ENRAGED and _try_assign_cover():
			_set_state(State.SEEK_COVER)
		else:
			_set_state(State.ADVANCE)


func _fire_suppression_round(target_pos: Vector3) -> void:
	var origin := _muzzle_point.global_position if _muzzle_point != null else (global_position + Vector3(0.0, eye_height - 0.25, 0.0))
	var aim_point := target_pos + Vector3(0.0, 1.15, 0.0)
	var base_dir := (aim_point - origin).normalized()
	if base_dir.is_zero_approx():
		base_dir = -global_transform.basis.z

	var spread_rad := deg_to_rad(burst_spread_deg)
	var spread_dir := base_dir.rotated(Vector3.UP, randf_range(-spread_rad, spread_rad))
	spread_dir = spread_dir.rotated(global_transform.basis.x, randf_range(-spread_rad * 0.65, spread_rad * 0.65)).normalized()

	if _weapon_node != null and _weapon_node.has_method("fire"):
		_weapon_node.call("fire", origin, spread_dir)
		return

	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return

	var query := PhysicsRayQueryParameters3D.create(origin, origin + spread_dir * max_fire_range)
	query.exclude = [get_rid()]
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return

	var collider: Object = hit.get("collider")
	if collider == null:
		return

	if collider is Node:
		var node := collider as Node
		if node.has_node("HealthComponent"):
			var hc := node.get_node("HealthComponent")
			if hc.has_method("apply_damage"):
				hc.call("apply_damage", bullet_damage)
				return
		if node.has_method("apply_damage"):
			node.call("apply_damage", bullet_damage)
		elif node.has_method("take_damage"):
			node.call("take_damage", bullet_damage)


func _begin_reload() -> void:
	_reload_timer = reload_duration
	if _weapon_node != null and _weapon_node.has_method("reload"):
		_weapon_node.call("reload")
	_set_state(State.RELOAD)


func _process_reload(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
	_reload_timer -= delta
	if _reload_timer <= 0.0:
		current_ammo = mag_size
		if _target != null and is_instance_valid(_target):
			_set_state(State.ADVANCE)
		else:
			_set_state(State.IDLE)


func _try_assign_cover() -> bool:
	var candidates := _collect_cover_candidates()
	if candidates.is_empty():
		_has_cover_target = false
		return false

	var best_point := Vector3.ZERO
	var best_score := -INF
	var threat_pos := _target.global_position if (_target != null and is_instance_valid(_target)) else last_known_target_pos

	for pt in candidates:
		var dist_from_self := global_position.distance_to(pt)
		if dist_from_self > cover_search_radius or dist_from_self < 1.5:
			continue

		var dist_to_threat := pt.distance_to(threat_pos)
		var distance_fitness := -absf(dist_to_threat - preferred_combat_distance)
		var travel_penalty := -dist_from_self * 0.35
		var occlusion_bonus := 8.0 if _point_has_cover_from(pt, threat_pos) else 0.0
		var score := distance_fitness + travel_penalty + occlusion_bonus

		if score > best_score:
			best_score = score
			best_point = pt

	if best_score == -INF:
		_has_cover_target = false
		return false

	_active_cover_pos = best_point
	_has_cover_target = true
	return true


func _collect_cover_candidates() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for pt in cover_points:
		result.append(pt)
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("cover_points"):
			if node is Node3D:
				result.append((node as Node3D).global_position)
	return result


func _point_has_cover_from(cover_pos: Vector3, threat_pos: Vector3) -> bool:
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var from := cover_pos + Vector3(0.0, 1.0, 0.0)
	var to := threat_pos + Vector3(0.0, 1.35, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var collider: Object = hit.get("collider")
	return collider != _target


func _find_nearest_player() -> Node3D:
	if not is_inside_tree():
		return null
	var nearest: Node3D = null
	var nearest_dist := detection_range
	for group_name in ["players", "player"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if node is Node3D and is_instance_valid(node):
				var n3d := node as Node3D
				var d := global_position.distance_to(n3d.global_position)
				if d <= nearest_dist:
					nearest_dist = d
					nearest = n3d
	return nearest


func _has_line_of_sight_to(target_node: Node3D) -> bool:
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var origin := global_position + Vector3(0.0, eye_height, 0.0)
	var target_pos := target_node.global_position + Vector3(0.0, 1.25, 0.0)
	var query := PhysicsRayQueryParameters3D.create(origin, target_pos)
	query.exclude = [get_rid()]
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	var collider: Object = hit.get("collider")
	return collider == target_node


func _steer_towards(destination: Vector3, speed: float, delta: float) -> void:
	var to_dest := destination - global_position
	to_dest.y = 0.0
	if to_dest.length_squared() < 0.001:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var dir := to_dest.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	_face_point(destination, delta)


func _face_point(point: Vector3, delta: float) -> void:
	var dir := point - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))


func _get_phase_burst_rounds() -> int:
	match current_phase:
		Phase.PHASE_1_TACTICAL:
			return burst_rounds_phase1
		Phase.PHASE_2_AGGRESSIVE:
			return burst_rounds_phase2
		Phase.PHASE_3_ENRAGED:
			return burst_rounds_phase3
	return burst_rounds_phase1


func _get_phase_burst_cooldown() -> float:
	match current_phase:
		Phase.PHASE_1_TACTICAL:
			return burst_cooldown
		Phase.PHASE_2_AGGRESSIVE:
			return burst_cooldown * 0.78
		Phase.PHASE_3_ENRAGED:
			return burst_cooldown * 0.55
	return burst_cooldown


func _get_phase_cover_hold_duration() -> float:
	match current_phase:
		Phase.PHASE_1_TACTICAL:
			return cover_hold_duration
		Phase.PHASE_2_AGGRESSIVE:
			return cover_hold_duration * 0.7
		Phase.PHASE_3_ENRAGED:
			return cover_hold_duration * 0.4
	return cover_hold_duration


func _set_state(new_state: int) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(state)


func _build_default_loot_table() -> Array[Dictionary]:
	if is_boss_tier:
		return [
			{"item_id": "usd_cash_bundle", "quantity": 1500, "rarity": "rare"},
			{"item_id": "syndicate_vault_keycard", "quantity": 1, "rarity": "epic"},
			{"item_id": "heavy_armor_plate", "quantity": 2, "rarity": "uncommon"},
		]
	return [
		{"item_id": "usd_cash_bundle", "quantity": 450, "rarity": "uncommon"},
		{"item_id": "heavy_armor_plate", "quantity": 1, "rarity": "common"},
	]


func _on_external_health_died(_actor: Node) -> void:
	if state != State.DEAD:
		health = 0.0
		_handle_death()


func _handle_death() -> void:
	if state == State.DEAD:
		return
	_set_state(State.DEAD)
	velocity = Vector3.ZERO
	_burst_rounds_remaining = 0

	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		col.set_deferred("disabled", true)

	loot_dropped.emit(boss_id, global_position, loot_table.duplicate(true))
	defeated.emit(self)
