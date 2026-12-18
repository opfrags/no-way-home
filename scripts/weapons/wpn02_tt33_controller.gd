class_name Wpn02TT33Controller
extends Node3D

## WPN-02: Vintage Tokarev TT-33 (7.62x25mm, unlocked S01_04)
## Strict-typed Godot 4.3 Forward+ weapon controller for No Way Home (Harare, Zimbabwe).
## Features:
##   - 8-round single-stack 7.62x25mm magazine with slide-lock on empty
##   - Exposed hammer with authentic half-cock safety toggle (locks trigger & slide)
##   - Unsuppressable 164 dB acoustic crack & high muzzle flash alert broadcast
##   - Physical 7.62x25mm bottleneck brass casing RigidBody3D ejection & pooling

signal fired(muzzle_origin: Vector3, muzzle_direction: Vector3, ammo_remaining: int)
signal dry_fired(reason: String)
signal half_cock_safety_changed(is_safe: bool)
signal reload_started(is_empty_reload: bool)
signal reload_finished(ammo_in_mag: int, ammo_reserve: int)
signal acoustic_alert_emitted(origin: Vector3, radius_m: float, decibels: float)
signal attachment_rejected(attachment_id: String, reason: String)
signal casing_ejected(casing: RigidBody3D)

enum HammerState {
	FIRED = 0,
	HALF_COCK_SAFETY = 1,
	FULL_COCK = 2,
}

const DATA_PATH: String = "res://data/weapons/wpn02_tt33.json"
const WEAPON_ID: String = "wpn02_tt33"
const UNLOCK_MISSION: String = "S01_04"
const MAGAZINE_CAPACITY: int = 8
const CAN_ATTACH_SUPPRESSOR: bool = false
const ACOUSTIC_DB: float = 164.0
const ACOUSTIC_ALERT_RADIUS_M: float = 145.0
const MUZZLE_FLASH_INTENSITY: float = 2.35
const MUZZLE_FLASH_DURATION_S: float = 0.065
const MAX_ACTIVE_CASINGS: int = 24
const CASING_LIFETIME_S: float = 18.0
const SLIDE_BLOWBACK_DISTANCE_M: float = 0.044

@export var ammo_in_mag: int = MAGAZINE_CAPACITY
@export var ammo_reserve: int = 32
@export var max_reserve_ammo: int = 64
@export var damage_base: float = 44.0
@export var armor_penetration: float = 0.68
@export var fire_cooldown_s: float = 60.0 / 320.0
@export var reload_time_tactical_s: float = 1.75
@export var reload_time_empty_s: float = 2.25
@export var spawn_physical_casings: bool = true

var hammer_state: HammerState = HammerState.FULL_COCK
var is_reloading: bool = false
var is_slide_locked_back: bool = false
var _fire_timer: float = 0.0
var _reload_timer: float = 0.0
var _flash_timer: float = 0.0
var _slide_recoil_alpha: float = 0.0
var _slide_rest_z: float = 0.0
var _active_casings: Array[RigidBody3D] = []
var _casing_mesh_template: Mesh = null

@onready var weapon_mesh_root: Node3D = get_node_or_null("TT33_Model") as Node3D
@onready var muzzle_marker: Marker3D = get_node_or_null("MuzzleMarker") as Marker3D
@onready var ejection_port_marker: Marker3D = get_node_or_null("EjectionPortMarker") as Marker3D
@onready var muzzle_flash_light: OmniLight3D = get_node_or_null("MuzzleMarker/MuzzleFlashLight") as OmniLight3D
@onready var fire_audio: AudioStreamPlayer3D = get_node_or_null("FireCrackAudio") as AudioStreamPlayer3D

var _slide_node: Node3D = null
var _hammer_node: Node3D = null


func _ready() -> void:
	_load_weapon_data()
	_bind_model_subnodes()
	_update_hammer_visual()
	if muzzle_flash_light != null:
		muzzle_flash_light.visible = false
		muzzle_flash_light.light_energy = 0.0


func _process(delta: float) -> void:
	if _fire_timer > 0.0:
		_fire_timer = maxf(0.0, _fire_timer - delta)

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if muzzle_flash_light != null:
			var t: float = _flash_timer / MUZZLE_FLASH_DURATION_S
			muzzle_flash_light.light_energy = MUZZLE_FLASH_INTENSITY * 3.5 * t
			muzzle_flash_light.visible = _flash_timer > 0.0

	if is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_complete_reload()

	_update_slide_animation(delta)


func is_safety_engaged() -> bool:
	return hammer_state == HammerState.HALF_COCK_SAFETY


func toggle_half_cock_safety() -> bool:
	if is_reloading:
		return is_safety_engaged()
	if hammer_state == HammerState.HALF_COCK_SAFETY:
		hammer_state = HammerState.FULL_COCK if ammo_in_mag > 0 else HammerState.FIRED
	else:
		hammer_state = HammerState.HALF_COCK_SAFETY
	_update_hammer_visual()
	half_cock_safety_changed.emit(is_safety_engaged())
	return is_safety_engaged()


func set_half_cock_safety(engaged: bool) -> void:
	if is_safety_engaged() == engaged:
		return
	toggle_half_cock_safety()


func can_fire() -> bool:
	if is_reloading:
		return false
	if is_safety_engaged():
		return false
	if _fire_timer > 0.0:
		return false
	if ammo_in_mag <= 0:
		return false
	return true


func fire() -> bool:
	if is_safety_engaged():
		dry_fired.emit("half_cock_safety_engaged")
		return false
	if is_reloading:
		dry_fired.emit("reloading")
		return false
	if _fire_timer > 0.0:
		return false
	if ammo_in_mag <= 0:
		hammer_state = HammerState.FIRED
		_update_hammer_visual()
		dry_fired.emit("magazine_empty")
		return false

	ammo_in_mag -= 1
	_fire_timer = fire_cooldown_s
	_slide_recoil_alpha = 1.0
	is_slide_locked_back = ammo_in_mag == 0
	hammer_state = HammerState.FULL_COCK if ammo_in_mag > 0 else HammerState.FIRED
	_update_hammer_visual()

	var origin: Vector3 = muzzle_marker.global_position if muzzle_marker != null else global_position
	var direction: Vector3 = (
		-muzzle_marker.global_transform.basis.z.normalized()
		if muzzle_marker != null
		else -global_transform.basis.z.normalized()
	)

	_trigger_muzzle_flash()
	if fire_audio != null and fire_audio.stream != null:
		fire_audio.play()

	# Unsuppressable 164 dB acoustic crack alert broadcast for Harare AI / ZRP stealth systems
	acoustic_alert_emitted.emit(origin, ACOUSTIC_ALERT_RADIUS_M, ACOUSTIC_DB)

	if spawn_physical_casings:
		_eject_brass_casing()

	fired.emit(origin, direction, ammo_in_mag)
	return true


func start_reload() -> bool:
	if is_reloading:
		return false
	if ammo_in_mag >= MAGAZINE_CAPACITY:
		return false
	if ammo_reserve <= 0:
		return false

	var was_empty: bool = ammo_in_mag == 0
	is_reloading = true
	_reload_timer = reload_time_empty_s if was_empty else reload_time_tactical_s
	reload_started.emit(was_empty)
	return true


func try_attach_suppressor(attachment_id: String = "suppressor_generic") -> bool:
	# Authentic TT-33 has an unthreaded flush barrel bushing; strictly unsuppressable.
	var reason: String = "TT-33 is unsuppressable (unthreaded flush barrel bushing; 164 dB crack)."
	attachment_rejected.emit(attachment_id, reason)
	return CAN_ATTACH_SUPPRESSOR


func get_acoustic_alert_radius_m() -> float:
	return ACOUSTIC_ALERT_RADIUS_M


func get_active_casing_count() -> int:
	_prune_invalid_casings()
	return _active_casings.size()


func _complete_reload() -> void:
	is_reloading = false
	var needed: int = MAGAZINE_CAPACITY - ammo_in_mag
	var loaded: int = mini(needed, ammo_reserve)
	ammo_in_mag += loaded
	ammo_reserve -= loaded
	is_slide_locked_back = false
	if hammer_state == HammerState.FIRED and ammo_in_mag > 0:
		hammer_state = HammerState.FULL_COCK
		_update_hammer_visual()
	reload_finished.emit(ammo_in_mag, ammo_reserve)


func _trigger_muzzle_flash() -> void:
	_flash_timer = MUZZLE_FLASH_DURATION_S
	if muzzle_flash_light != null:
		muzzle_flash_light.visible = true
		muzzle_flash_light.light_energy = MUZZLE_FLASH_INTENSITY * 3.5


func _eject_brass_casing() -> RigidBody3D:
	_prune_invalid_casings()
	while _active_casings.size() >= MAX_ACTIVE_CASINGS:
		var oldest: RigidBody3D = _active_casings.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	var casing := RigidBody3D.new()
	casing.name = "TT33_BrassCasing_762x25"
	casing.mass = 0.0042
	casing.continuous_cd = true

	var mesh_inst := MeshInstance3D.new()
	if _casing_mesh_template != null:
		mesh_inst.mesh = _casing_mesh_template
	else:
		var fallback := CylinderMesh.new()
		fallback.top_radius = 0.0042
		fallback.bottom_radius = 0.0049
		fallback.height = 0.0251
		mesh_inst.mesh = fallback
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.82, 0.62, 0.22)
		mat.metallic = 0.95
		mat.roughness = 0.22
		mesh_inst.material_override = mat
	casing.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.0049
	shape.height = 0.0251
	col.shape = shape
	casing.add_child(col)

	var spawn_xform: Transform3D = (
		ejection_port_marker.global_transform
		if ejection_port_marker != null
		else global_transform
	)

	var parent_target: Node = get_tree().current_scene if (is_inside_tree() and get_tree().current_scene != null) else get_parent()
	if parent_target == null:
		parent_target = self
	parent_target.add_child(casing)
	casing.global_transform = spawn_xform

	# Right-upward-rearward impulse matching TT-33 top-right ejection port
	var local_impulse := Vector3(1.45, 1.85, 0.35)
	casing.apply_central_impulse((spawn_xform.basis * local_impulse) * casing.mass)
	casing.angular_velocity = Vector3(18.0, -9.5, 24.0)

	_active_casings.append(casing)
	casing_ejected.emit(casing)

	if is_inside_tree():
		var timer: SceneTreeTimer = get_tree().create_timer(CASING_LIFETIME_S)
		timer.timeout.connect(func() -> void:
			if is_instance_valid(casing):
				casing.queue_free()
		)
	return casing


func _prune_invalid_casings() -> void:
	var kept: Array[RigidBody3D] = []
	for c: RigidBody3D in _active_casings:
		if is_instance_valid(c):
			kept.append(c)
	_active_casings = kept


func _bind_model_subnodes() -> void:
	if weapon_mesh_root == null:
		return
	_slide_node = weapon_mesh_root.find_child("TT33_Slide", true, false) as Node3D
	if _slide_node != null:
		_slide_rest_z = _slide_node.position.z
	_hammer_node = weapon_mesh_root.find_child("TT33_Hammer", true, false) as Node3D

	# Hide studio display extras in gameplay and capture the 7.62x25mm brass casing mesh as template
	var extras: Node3D = weapon_mesh_root.find_child("TT33_Display_Extras", true, false) as Node3D
	if extras != null:
		var casing_node: MeshInstance3D = extras.find_child("TT33_Casing_762x25_01", true, false) as MeshInstance3D
		if casing_node != null:
			_casing_mesh_template = casing_node.mesh
		extras.visible = false


func _update_hammer_visual() -> void:
	if _hammer_node == null:
		return
	match hammer_state:
		HammerState.FIRED:
			_hammer_node.rotation_degrees.x = 0.0
		HammerState.HALF_COCK_SAFETY:
			_hammer_node.rotation_degrees.x = -22.0
		HammerState.FULL_COCK:
			_hammer_node.rotation_degrees.x = -52.0


func _update_slide_animation(delta: float) -> void:
	if _slide_node == null:
		return
	if is_slide_locked_back:
		_slide_recoil_alpha = move_toward(_slide_recoil_alpha, 1.0, delta * 18.0)
	else:
		_slide_recoil_alpha = move_toward(_slide_recoil_alpha, 0.0, delta * 14.0)
	_slide_node.position.z = _slide_rest_z + (_slide_recoil_alpha * SLIDE_BLOWBACK_DISTANCE_M)


func _load_weapon_data() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		return
	var raw_text: String = FileAccess.get_file_as_string(DATA_PATH)
	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		var data: Dictionary = parsed
		damage_base = float(data.get("damage_base", damage_base))
		armor_penetration = float(data.get("armor_penetration", armor_penetration))
		max_reserve_ammo = int(data.get("max_reserve_ammo", max_reserve_ammo))
		reload_time_tactical_s = float(data.get("reload_time_tactical_s", reload_time_tactical_s))
		reload_time_empty_s = float(data.get("reload_time_empty_s", reload_time_empty_s))
		var rpm: float = float(data.get("fire_rate_rpm", 320.0))
		if rpm > 0.0:
			fire_cooldown_s = 60.0 / rpm
