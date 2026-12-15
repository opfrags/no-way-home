extends CharacterBody3D
## =============================================================================
## No Way Home — PlayerController (grounded on-foot movement)
## -----------------------------------------------------------------------------
## One pawn per story character. Slot 0 = Munashe/Jeremy, slot 1 = Tariro.
## Works unchanged in solo (GameContext switches which pawn reads input) and in
## 2-player local co-op (both pawns read their own p1_/p2_ action set).
##
## Required node hierarchy (scenes/player/player.tscn):
##   Player (CharacterBody3D, THIS SCRIPT)
##   ├── Collision        (CollisionShape3D, capsule 1.8 m)
##   ├── Body             (MeshInstance3D — swap for the approved character .glb)
##   ├── CameraRig        (Node3D, player_camera_rig.gd)
##   │   └── SpringArm (SpringArm3D) └── Camera (Camera3D)
##   └── InteractionArea  (Area3D, sphere ~2.2 m, monitors Interactable areas)
##
## Exported parameters: speeds, acceleration, jump, crouch height, reach.
##
## Extension notes for other agents:
##   - Swap $Body for a rigged character GLB and drive an AnimationTree from
##     `get_planar_speed()` / `is_on_floor()`; do not move movement code there.
##   - Combat adds a state check at the top of _physics_process; keep DRIVING
##     first so vehicles always win over combat input.
##   - All interaction goes through Interactable.interact(); add new verbs by
##     subclassing Interactable, never by special-casing this script.
## =============================================================================

class_name PlayerController

signal vehicle_entered(vehicle: Node3D)
signal vehicle_exited(vehicle: Node3D)
signal interacted(target: Node)

@export_range(0, 1) var player_slot: int = 0
@export var character_name: String = "Munashe"
@export var walk_speed: float = 4.2
@export var sprint_speed: float = 7.4
@export var crouch_speed: float = 2.0
@export var acceleration: float = 14.0
@export var friction: float = 16.0
@export var jump_velocity: float = 4.6
@export var rotation_speed: float = 12.0
@export var interaction_reach: float = 3.0

var controlled: bool = true
var is_crouching: bool = false
## Set while this pawn sits in a car; the vehicle controls the world position.
var driving_vehicle: Node3D = null
## InteriorZone the pawn is currently inside (null = out on the street).
var current_zone: Node = null

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _seat: Node3D = null
var _exit_marker: Node3D = null
var _nearby: Array = []
var _interact_was_down: bool = false
var _switch_was_down: bool = false

@onready var collision: CollisionShape3D = $Collision
@onready var camera_rig: Node3D = $CameraRig
@onready var interaction_area: Area3D = $InteractionArea


func _ready() -> void:
	add_to_group("players")
	GameContext.register_player(player_slot, self)
	if interaction_area:
		interaction_area.area_entered.connect(_on_area_entered)
		interaction_area.area_exited.connect(_on_area_exited)
	set_controlled(GameContext.is_controlled(player_slot))


func _exit_tree() -> void:
	GameContext.unregister_player(player_slot)


## Maps a verb to this pawn's input action, e.g. slot 1 -> "p2_interact".
func action(verb: String) -> String:
	return "p%d_%s" % [player_slot + 1, verb]


func set_controlled(value: bool) -> void:
	controlled = value
	if camera_rig and camera_rig.has_method("set_controlled"):
		camera_rig.set_controlled(value)


func get_planar_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func _physics_process(delta: float) -> void:
	# --- Driving wins over everything: glue the pawn to its seat -------------
	if driving_vehicle != null:
		if is_instance_valid(_seat):
			global_position = _seat.global_position
		_poll_buttons()
		return

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	# An uncontrolled pawn (the character you switched away from) stays put but
	# still falls and collides, so it never floats or sinks through the street.
	if controlled:
		_apply_movement(delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, friction * delta)

	move_and_slide()
	_poll_buttons()


func _apply_movement(delta: float) -> void:
	var raw := Input.get_vector(action("move_left"), action("move_right"),
		action("move_forward"), action("move_back"))
	var yaw_basis: Basis = camera_rig.get_yaw_basis() if camera_rig else Basis.IDENTITY
	var direction := (yaw_basis * Vector3(raw.x, 0.0, raw.y)).normalized()

	is_crouching = Input.is_action_pressed(action("crouch"))
	var speed := walk_speed
	if is_crouching:
		speed = crouch_speed
	elif Input.is_action_pressed(action("sprint")):
		speed = sprint_speed

	if direction != Vector3.ZERO:
		velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
		# Face travel direction, not camera direction — keeps strafing readable.
		var target_yaw := atan2(direction.x, direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, rotation_speed * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, friction * delta)

	if Input.is_action_pressed(action("jump")) and is_on_floor() and not is_crouching:
		velocity.y = jump_velocity


## Edge-detected polling (not _unhandled_input) so gamepad, keyboard and
## automated headless tests all drive the same code path.
func _poll_buttons() -> void:
	var interact_down := controlled and Input.is_action_pressed(action("interact"))
	if interact_down and not _interact_was_down:
		if driving_vehicle != null:
			exit_vehicle()
		else:
			try_interact()
	_interact_was_down = interact_down

	var switch_down := controlled and Input.is_action_pressed(action("switch_character"))
	if switch_down and not _switch_was_down and driving_vehicle == null:
		GameContext.switch_to_next()
	_switch_was_down = switch_down


# --- Interaction ------------------------------------------------------------
func _on_area_entered(area: Area3D) -> void:
	if area is Interactable and not _nearby.has(area):
		_nearby.append(area)


func _on_area_exited(area: Area3D) -> void:
	_nearby.erase(area)


## Nearest usable Interactable within reach; null when nothing is in range.
func get_interaction_target() -> Node:
	var best: Node = null
	var best_distance := interaction_reach
	for candidate in _nearby:
		if not is_instance_valid(candidate) or not candidate.can_interact(self):
			continue
		var distance := global_position.distance_to(candidate.global_position)
		if distance <= best_distance:
			best_distance = distance
			best = candidate
	return best


func try_interact() -> bool:
	var target := get_interaction_target()
	if target == null:
		return false
	target.interact(self)
	interacted.emit(target)
	return true


# --- Vehicles ---------------------------------------------------------------
## Called by VehicleSeat.interact(). The pawn stops simulating movement and
## pins itself to the seat; the car reads this pawn's p1_/p2_ action prefix.
func enter_vehicle(vehicle: Node3D, seat: Node3D, exit_marker: Node3D = null) -> void:
	if driving_vehicle != null or vehicle == null:
		return
	driving_vehicle = vehicle
	_seat = seat
	_exit_marker = exit_marker
	velocity = Vector3.ZERO
	if "is_occupied" in vehicle:
		vehicle.is_occupied = true
	if "active_driver_prefix" in vehicle:
		vehicle.active_driver_prefix = "p%d_" % [player_slot + 1]
	# Deferred: toggling shapes inside a physics callback is not allowed.
	collision.set_deferred("disabled", true)
	visible = false
	vehicle_entered.emit(vehicle)


func exit_vehicle() -> void:
	if driving_vehicle == null:
		return
	var vehicle := driving_vehicle
	var landing := global_position
	if is_instance_valid(_exit_marker):
		landing = _exit_marker.global_position
	if "is_occupied" in vehicle:
		vehicle.is_occupied = false
	driving_vehicle = null
	_seat = null
	_exit_marker = null
	global_position = landing
	velocity = Vector3.ZERO
	_sync_physics_transform()
	collision.set_deferred("disabled", false)
	visible = true
	vehicle_exited.emit(vehicle)


## Pushes the new transform straight into the physics server.
## Without this, re-enabling a collision shape in the same frame as a teleport
## makes the server resolve penetration against the OLD position — which fired
## the parked kombi away at 70 m/s the first time a driver stepped out.
func _sync_physics_transform() -> void:
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)


# --- Doorways / interiors ---------------------------------------------------
## Instant relocation used by Doorway. Keeps velocity zeroed so the pawn does
## not carry street momentum into a shop interior.
func teleport_to(target_position: Vector3, target_yaw: float = NAN) -> void:
	global_position = target_position
	velocity = Vector3.ZERO
	_sync_physics_transform()
	if not is_nan(target_yaw):
		rotation.y = target_yaw
		if camera_rig and "yaw" in camera_rig:
			camera_rig.yaw = target_yaw
