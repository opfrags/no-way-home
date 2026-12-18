class_name Wpn01Cz75Controller
extends Node3D
## WPN-01: Worn CZ-75 (9x19mm, 12-round capacity earned in Mission M04).
## No Way Home — Godot 4.3 Forward+, strict-typed GDScript, 100% Harare, Zimbabwe.
## Zero gun shops: ammo and spent 9mm brass casings are scavenged/reclaimed in-world.

signal shot_fired(remaining_mag: int, chamber_loaded: bool, suppressed: bool)
signal slide_locked_open()
signal mag_check_started(witness_readout: Dictionary)
signal mag_check_ended()
signal reloaded(new_mag_rounds: int, chamber_loaded: bool, remaining_reserve: int)
signal brass_casing_spawned(casing_node: RigidBody3D)
signal brass_casing_picked_up(total_collected: int)
signal suppressor_state_changed(attached: bool, attachment_id: String, noise_radius_m: float)

enum ActionState {
	READY,
	FIRING,
	SLIDE_LOCKED,
	MAG_CHECK,
	RELOADING,
}

const WEAPON_ID: String = "wpn01_cz75"
const DISPLAY_NAME: String = "Worn CZ-75 (9x19mm)"
const CALIBER: String = "9x19mm"
const MAGAZINE_CAPACITY: int = 12
const UNLOCK_MISSION_ID: String = "M04"
const GUN_SHOP_PURCHASABLE: bool = false
const WITNESS_HOLE_THRESHOLDS: Array[int] = [2, 4, 6, 8, 10, 12]

const NOISE_RADIUS_UNSUPPRESSED_M: float = 42.0
const NOISE_RADIUS_SUPPRESSED_M: float = 11.5
const SLIDE_BLOWBACK_Z_M: float = 0.044
const MAG_CHECK_DROP_Y_M: float = -0.042
const MAG_CHECK_TILT_DEG: float = 28.0

@export_group("Ammo & Condition")
@export_range(0, 12) var mag_rounds: int = MAGAZINE_CAPACITY
@export var chamber_loaded: bool = true
@export_range(0, 240) var reserve_rounds: int = 24
@export_range(0.0, 1.0) var wear_condition: float = 0.72

@export_group("Ballistics & Physics")
@export var fire_cooldown_sec: float = 0.145
@export var casing_ejection_speed: float = 2.4
@export var casing_pickup_radius_m: float = 0.45
@export var max_active_world_casings: int = 48

@export_group("Scene Hooks")
@export var slide_node_path: NodePath = NodePath("CZ75Model/WPN01_CZ75_Root/Slide_Steel")
@export var magazine_node_path: NodePath = NodePath("CZ75Model/WPN01_CZ75_Root/Magazine_12rd")
@export var muzzle_socket_path: NodePath = NodePath("Muzzle_Socket")
@export var suppressor_mount_path: NodePath = NodePath("Muzzle_Socket/SuppressorMountHook")
@export var ejection_port_path: NodePath = NodePath("EjectionPort_Socket")
@export var casing_mesh_template: Mesh = null

var current_state: ActionState = ActionState.READY
var collected_brass_casings: int = 0
var suppressor_attached: bool = false
var suppressor_id: String = ""
var active_casings: Array[RigidBody3D] = []

var _fire_timer: float = 0.0
var _slide_rest_pos: Vector3 = Vector3.ZERO
var _mag_rest_pos: Vector3 = Vector3.ZERO
var _mag_rest_rot: Vector3 = Vector3.ZERO
var _slide_node: Node3D = null
var _mag_node: Node3D = null
var _muzzle_socket: Marker3D = null
var _suppressor_hook: Node3D = null
var _ejection_socket: Marker3D = null
var _attached_suppressor_node: Node3D = null


func _ready() -> void:
	_resolve_scene_hooks()
	if not chamber_loaded and mag_rounds == 0:
		current_state = ActionState.SLIDE_LOCKED
		_apply_slide_offset(SLIDE_BLOWBACK_Z_M)


func _process(delta: float) -> void:
	if _fire_timer > 0.0:
		_fire_timer = maxf(0.0, _fire_timer - delta)
		if _fire_timer == 0.0 and current_state == ActionState.FIRING:
			current_state = ActionState.READY
			_apply_slide_offset(0.0)


func _resolve_scene_hooks() -> void:
	_slide_node = get_node_or_null(slide_node_path) as Node3D
	_mag_node = get_node_or_null(magazine_node_path) as Node3D
	_muzzle_socket = get_node_or_null(muzzle_socket_path) as Marker3D
	_suppressor_hook = get_node_or_null(suppressor_mount_path) as Node3D
	_ejection_socket = get_node_or_null(ejection_port_path) as Marker3D

	if _slide_node != null:
		_slide_rest_pos = _slide_node.position
	if _mag_node != null:
		_mag_rest_pos = _mag_node.position
		_mag_rest_rot = _mag_node.rotation


func get_total_loaded_rounds() -> int:
	return mag_rounds + (1 if chamber_loaded else 0)


func get_current_noise_radius_m() -> float:
	return NOISE_RADIUS_SUPPRESSED_M if suppressor_attached else NOISE_RADIUS_UNSUPPRESSED_M


func can_fire() -> bool:
	return current_state == ActionState.READY and chamber_loaded and _fire_timer <= 0.0


func fire(world_parent: Node3D = null) -> bool:
	if not can_fire():
		return false

	# Consume chambered 9x19mm round
	chamber_loaded = false
	current_state = ActionState.FIRING
	_fire_timer = fire_cooldown_sec
	_apply_slide_offset(SLIDE_BLOWBACK_Z_M)

	# Eject physical 9x19mm spent brass casing
	spawn_spent_brass_casing(world_parent)

	# Feed next round from 12-rd magazine or lock slide open on empty
	if mag_rounds > 0:
		mag_rounds -= 1
		chamber_loaded = true
	else:
		current_state = ActionState.SLIDE_LOCKED
		_fire_timer = 0.0
		slide_locked_open.emit()

	shot_fired.emit(mag_rounds, chamber_loaded, suppressor_attached)
	return true


func get_witness_hole_readout() -> Dictionary:
	var filled_holes: int = 0
	var hole_states: Array[bool] = []
	for threshold: int in WITNESS_HOLE_THRESHOLDS:
		var has_brass: bool = mag_rounds >= threshold
		hole_states.append(has_brass)
		if has_brass:
			filled_holes += 1

	var band_label: String = "EMPTY"
	if mag_rounds >= 11:
		band_label = "FULL"
	elif mag_rounds >= 7:
		band_label = "OVER_HALF"
	elif mag_rounds >= 3:
		band_label = "LOW"
	elif mag_rounds >= 1:
		band_label = "CRITICAL"

	return {
		"mag_rounds": mag_rounds,
		"mag_capacity": MAGAZINE_CAPACITY,
		"chamber_loaded": chamber_loaded,
		"filled_holes": filled_holes,
		"total_holes": WITNESS_HOLE_THRESHOLDS.size(),
		"hole_states": hole_states,
		"band": band_label,
	}


func begin_witness_hole_mag_check() -> Dictionary:
	if current_state == ActionState.FIRING or current_state == ActionState.RELOADING:
		return {}

	current_state = ActionState.MAG_CHECK
	if _mag_node != null:
		_mag_node.position = _mag_rest_pos + Vector3(0.0, MAG_CHECK_DROP_Y_M, 0.014)
		_mag_node.rotation = _mag_rest_rot + Vector3(0.0, deg_to_rad(MAG_CHECK_TILT_DEG), 0.0)

	var readout: Dictionary = get_witness_hole_readout()
	mag_check_started.emit(readout)
	return readout


func end_witness_hole_mag_check() -> void:
	if current_state != ActionState.MAG_CHECK:
		return

	if _mag_node != null:
		_mag_node.position = _mag_rest_pos
		_mag_node.rotation = _mag_rest_rot

	current_state = ActionState.READY if chamber_loaded else ActionState.SLIDE_LOCKED
	mag_check_ended.emit()


func reload() -> int:
	if reserve_rounds <= 0:
		return 0
	if current_state == ActionState.FIRING:
		return 0

	var needed: int = MAGAZINE_CAPACITY - mag_rounds
	if not chamber_loaded:
		# Slide-lock reload can also chamber 1 round from the newly inserted mag
		if needed <= 0 and mag_rounds > 0:
			mag_rounds -= 1
			chamber_loaded = true
			current_state = ActionState.READY
			_apply_slide_offset(0.0)
			reloaded.emit(mag_rounds, chamber_loaded, reserve_rounds)
			return 0

	if needed <= 0:
		return 0

	current_state = ActionState.RELOADING
	var loaded_now: int = mini(needed, reserve_rounds)
	mag_rounds += loaded_now
	reserve_rounds -= loaded_now

	if not chamber_loaded and mag_rounds > 0:
		mag_rounds -= 1
		chamber_loaded = true

	current_state = ActionState.READY if chamber_loaded else ActionState.SLIDE_LOCKED
	_apply_slide_offset(0.0 if chamber_loaded else SLIDE_BLOWBACK_Z_M)
	reloaded.emit(mag_rounds, chamber_loaded, reserve_rounds)
	return loaded_now


func spawn_spent_brass_casing(world_parent: Node3D = null) -> RigidBody3D:
	var casing: RigidBody3D = RigidBody3D.new()
	casing.name = "BrassCasing9x19_%d" % Time.get_ticks_usec()
	casing.mass = 0.0042  # 4.2 grams real 9x19mm brass casing
	casing.set_meta("item_type", "brass_casing_9x19")
	casing.set_meta("forensic_evidence", true)
	casing.set_meta("pickup_radius_m", casing_pickup_radius_m)

	var col_shape: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 0.005
	cyl.height = 0.0192
	col_shape.shape = cyl
	casing.add_child(col_shape)

	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	if casing_mesh_template != null:
		mesh_inst.mesh = casing_mesh_template
	else:
		var fallback_cyl: CylinderMesh = CylinderMesh.new()
		fallback_cyl.top_radius = 0.0048
		fallback_cyl.bottom_radius = 0.00495
		fallback_cyl.height = 0.01915
		mesh_inst.mesh = fallback_cyl
	casing.add_child(mesh_inst)

	var pickup_area: Area3D = Area3D.new()
	pickup_area.name = "BrassPickupZone"
	var pickup_col: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = casing_pickup_radius_m
	pickup_col.shape = sphere
	pickup_area.add_child(pickup_col)
	casing.add_child(pickup_area)

	var target_parent: Node = world_parent if world_parent != null else get_parent()
	if target_parent != null:
		target_parent.add_child(casing)
	else:
		add_child(casing)

	var spawn_xform: Transform3D = global_transform
	if _ejection_socket != null and _ejection_socket.is_inside_tree():
		spawn_xform = _ejection_socket.global_transform
	casing.global_transform = spawn_xform

	# Right (+X), Up (+Y), slightly Rearward (+Z in Godot -Z-forward space)
	var eject_dir: Vector3 = (
		spawn_xform.basis.x * 0.78
		+ spawn_xform.basis.y * 0.52
		+ spawn_xform.basis.z * 0.34
	).normalized()
	casing.linear_velocity = eject_dir * casing_ejection_speed
	casing.angular_velocity = Vector3(14.0, -9.0, 22.0)

	active_casings.append(casing)
	if active_casings.size() > max_active_world_casings:
		var oldest: RigidBody3D = active_casings.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	brass_casing_spawned.emit(casing)
	return casing


func pickup_brass_casing(casing: RigidBody3D) -> bool:
	if casing == null or not is_instance_valid(casing):
		return false
	if String(casing.get_meta("item_type", "")) != "brass_casing_9x19":
		return false

	var idx: int = active_casings.find(casing)
	if idx != -1:
		active_casings.remove_at(idx)

	collected_brass_casings += 1
	casing.queue_free()
	brass_casing_picked_up.emit(collected_brass_casings)
	return true


func attach_suppressor(attachment_id: String, attachment_scene: PackedScene = null) -> bool:
	if attachment_id.is_empty():
		return false
	if suppressor_attached:
		detach_suppressor()

	suppressor_attached = true
	suppressor_id = attachment_id

	if attachment_scene != null and _suppressor_hook != null:
		var inst: Node = attachment_scene.instantiate()
		if inst is Node3D:
			_attached_suppressor_node = inst as Node3D
			_suppressor_hook.add_child(_attached_suppressor_node)

	suppressor_state_changed.emit(true, suppressor_id, get_current_noise_radius_m())
	return true


func detach_suppressor() -> String:
	if not suppressor_attached:
		return ""

	var removed_id: String = suppressor_id
	suppressor_attached = false
	suppressor_id = ""

	if _attached_suppressor_node != null and is_instance_valid(_attached_suppressor_node):
		_attached_suppressor_node.queue_free()
	_attached_suppressor_node = null

	suppressor_state_changed.emit(false, "", get_current_noise_radius_m())
	return removed_id


func _apply_slide_offset(z_offset_m: float) -> void:
	if _slide_node != null:
		_slide_node.position = _slide_rest_pos + Vector3(0.0, 0.0, z_offset_m)
