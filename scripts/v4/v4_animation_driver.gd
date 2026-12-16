class_name V4AnimationDriver
extends Node3D
## =============================================================================
## No Way Home (V4) — Full Character Animation Driver
## -----------------------------------------------------------------------------
## Upgrades V3AnimationDriver with a complete, expressive locomotion state
## machine while preserving ALL V3 visual & stability guarantees:
##   1. Freya NEVER disappears across any state (idle, walk, run, slide, crouch,
##      jump, air, land, land_roll, strafe, turn, interact, driving).
##   2. Fallback capsule/cylinder permanently purged when any real model loads.
##   3. Root-motion X/Z translation drift stripped and Y bob clamped
##      (MAX_ROOT_BOB_Y = 0.025) so meshes stay locked to pawn origin.
##   4. Matte PBR material sanitization (roughness 0.72..0.92, metallic 0.0,
##      metallic_specular 0.18, clearcoat/rim disabled) — zero plastic glare.
##
## Supported V4 Locomotion States:
##   "idle", "walk", "run", "slide", "crouch", "crouch_walk",
##   "jump_takeoff", "air", "land", "land_roll",
##   "strafe", "turn_left", "turn_right", "interact", "driving"
## =============================================================================

signal character_loaded(character_id: String, display_name: String, rig_mode: String)

const FREYA_GLB_PATH := "res://private_content/Freya.glb"
const ROKOKO_IDLE_PATH := "res://approved_idle_link.tres"
const ROKOKO_WALK_PATH := "res://approved_walk_link.tres"
const ROKOKO_AUTHORED_STRIDE_MPS := 1.15
const ROKOKO_IDLE_GROUND_OFFSET_Y := -0.020
const MAX_ROOT_BOB_Y := 0.025

const CHARACTER_ROSTER: Array[Dictionary] = [
	{
		"id": "freya",
		"display_name": "Freya",
		"paths": [
			"res://private_content/Freya.glb",
		],
		"use_rokoko": true,
		"sole_offset_y": 0.0008,
		"height": 1.72,
	},
	{
		"id": "munashe",
		"display_name": "Munashe",
		"paths": [
			"res://assets/characters/munashe_jeremy.glb",
			"res://assets/blender/characters/munashe_jeremy.glb",
		],
		"use_rokoko": false,
		"sole_offset_y": 0.0,
		"height": 1.80,
	},
	{
		"id": "tariro",
		"display_name": "Tariro",
		"paths": [
			"res://assets/characters/tariro.glb",
			"res://assets/blender/characters/tariro.glb",
		],
		"use_rokoko": false,
		"sole_offset_y": 0.0,
		"height": 1.70,
	},
	{
		"id": "gary",
		"display_name": "Gary",
		"paths": [
			"res://assets/characters/gary.glb",
			"res://assets/blender/characters/gary.glb",
		],
		"use_rokoko": false,
		"sole_offset_y": 0.0,
		"height": 1.82,
	},
]


## ClipBridge drives Rokoko / embedded skeletal AnimationPlayer crossfades and
## speed_scale without ever mutating the character root transform.
class ClipBridge extends RefCounted:
	var _player: AnimationPlayer = null
	var _idle: StringName = &""
	var _walk: StringName = &""
	var _stride_speed: float = 1.15

	func configure(player: AnimationPlayer, idle: StringName, walk: StringName, stride_speed: float) -> bool:
		_player = null
		if not is_instance_valid(player) or idle == walk or not is_finite(stride_speed) or stride_speed <= 0.0:
			return false
		for clip_name: StringName in [idle, walk]:
			if not player.has_animation(clip_name):
				return false
			var clip: Animation = player.get_animation(clip_name)
			if clip == null or clip.length <= 0.0 or clip.loop_mode == Animation.LOOP_NONE:
				return false
		_player = player
		_idle = idle
		_walk = walk
		_stride_speed = stride_speed
		return true

	func is_configured() -> bool:
		return is_instance_valid(_player)

	func apply_ground_speed(metres_per_second: float) -> bool:
		if not is_instance_valid(_player) or not is_finite(metres_per_second) or metres_per_second < 0.0:
			return false
		var moving: bool = metres_per_second >= 0.12
		var clip: StringName = _walk if moving else _idle
		if _player.current_animation != clip or not _player.is_playing():
			_player.play(clip, 0.15)
		_player.speed_scale = clampf(metres_per_second / _stride_speed, 0.55, 1.65) if moving else 1.0
		return true

	func apply_sprint_speed(metres_per_second: float) -> bool:
		if not is_instance_valid(_player) or not is_finite(metres_per_second) or metres_per_second < 0.0:
			return false
		if _player.current_animation != _walk or not _player.is_playing():
			_player.play(_walk, 0.12)
		_player.speed_scale = clampf((metres_per_second / _stride_speed) * 0.52, 1.55, 2.25)
		return true

	func apply_crouch_walk_speed(metres_per_second: float) -> bool:
		if not is_instance_valid(_player) or not is_finite(metres_per_second) or metres_per_second < 0.0:
			return false
		if _player.current_animation != _walk or not _player.is_playing():
			_player.play(_walk, 0.14)
		_player.speed_scale = clampf(metres_per_second / _stride_speed, 0.45, 0.95)
		return true

	func apply_strafe_speed(metres_per_second: float) -> bool:
		if not is_instance_valid(_player) or not is_finite(metres_per_second) or metres_per_second < 0.0:
			return false
		if _player.current_animation != _walk or not _player.is_playing():
			_player.play(_walk, 0.12)
		_player.speed_scale = clampf(metres_per_second / _stride_speed, 0.60, 1.35)
		return true

	func apply_slide_pose() -> bool:
		if not is_instance_valid(_player):
			return false
		if _player.current_animation != _walk or not _player.is_playing():
			_player.play(_walk, 0.08)
		_player.speed_scale = 0.12
		return true

	func apply_air_pose() -> bool:
		if not is_instance_valid(_player):
			return false
		if _player.current_animation != _walk or not _player.is_playing():
			_player.play(_walk, 0.12)
		_player.speed_scale = 0.22
		return true

	func apply_roll_pose() -> bool:
		if not is_instance_valid(_player):
			return false
		if _player.current_animation != _walk or not _player.is_playing():
			_player.play(_walk, 0.06)
		_player.speed_scale = 0.35
		return true

	func apply_driving_pose() -> bool:
		if not is_instance_valid(_player):
			return false
		if _player.current_animation != _idle or not _player.is_playing():
			_player.play(_idle, 0.12)
		_player.speed_scale = 0.35
		return true

	func apply_idle_pose(blend_time: float = 0.15) -> bool:
		if not is_instance_valid(_player):
			return false
		if _player.current_animation != _idle or not _player.is_playing():
			_player.play(_idle, blend_time)
		_player.speed_scale = 1.0
		return true


@export var auto_load_on_ready: bool = true

var _available_ids: Array[String] = []
var _active_character_id: String = "stylized"
var _active_display_name: String = "Munashe (Stylized)"
var _rig_mode: String = "stylized_rig"  # "rokoko_skeletal", "articulated_glb", "stylized_rig"

var _visual_carrier: Node3D = null
var _model_root: Node3D = null
var _fallback_rig: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _clip_bridge: ClipBridge = null
var _base_carrier_y: float = 0.0

# Articulated pivots (used by both articulated_glb and stylized_rig)
var _pelvis_pivot: Node3D = null
var _torso_pivot: Node3D = null
var _head_pivot: Node3D = null
var _arm_l_pivot: Node3D = null
var _arm_r_pivot: Node3D = null
var _leg_l_pivot: Node3D = null
var _leg_r_pivot: Node3D = null
var _pelvis_base_y: float = 0.94

# Animation phase & smoothing state
var _stride_phase: float = 0.0
var _idle_time: float = 0.0
var _land_impact_strength: float = 0.0
var _roll_progress: float = 0.0
var _interact_progress: float = 0.0
var _strafe_dir: float = 0.0       # -1.0 (left) .. +1.0 (right)
var _driving_steer: float = 0.0    # -1.0 (right) .. +1.0 (left)
var _smoothed_pitch: float = 0.0
var _smoothed_yaw: float = 0.0
var _smoothed_roll: float = 0.0
var _smoothed_y_offset: float = 0.0
var _smoothed_scale: Vector3 = Vector3.ONE
var _last_state: String = "idle"


func _ready() -> void:
	_scan_available_characters()
	if auto_load_on_ready:
		load_default_character()


## Scans disk for available playable character GLBs in roster order.
func refresh_available_characters() -> Array[String]:
	_scan_available_characters()
	return _available_ids.duplicate()


func get_available_characters() -> Array[String]:
	return _available_ids.duplicate()


func get_active_character_id() -> String:
	return _active_character_id


func get_active_character_name() -> String:
	return _active_display_name


func get_rig_mode() -> String:
	return _rig_mode


## Returns the active character visual carrier node (for visibility/QA checks).
func get_character_visual() -> Node3D:
	return _visual_carrier


## Loads the highest-priority available character:
## Freya (if private_content/Freya.glb exists) -> Munashe -> Tariro -> Gary -> Stylized rig.
func load_default_character() -> String:
	_scan_available_characters()
	for char_id: String in _available_ids:
		if load_character(char_id):
			return _active_character_id
	_build_stylized_rig()
	return _active_character_id


## Cycles to the next available playable character in roster order.
## If only 0 or 1 GLB character is present, retains the active rig with 0 errors.
func cycle_character() -> String:
	_scan_available_characters()
	if _available_ids.is_empty():
		if _visual_carrier == null:
			_build_stylized_rig()
		return _active_character_id

	var idx: int = _available_ids.find(_active_character_id)
	var count: int = _available_ids.size()
	for step: int in range(1, count + 1):
		var candidate_id: String = _available_ids[(idx + step) % count]
		if candidate_id == _active_character_id and count == 1:
			return _active_character_id
		if load_character(candidate_id):
			return _active_character_id
	return _active_character_id


## Loads a specific character by id ("freya", "munashe", "tariro", "gary", or "stylized").
func load_character(character_id: String) -> bool:
	var target_id: String = character_id.to_lower().strip_edges()
	if target_id == "stylized":
		_build_stylized_rig()
		return true

	var entry: Dictionary = _find_roster_entry(target_id)
	if entry.is_empty():
		return false

	var resolved_path: String = _resolve_first_existing_path(entry.get("paths", []))
	if resolved_path.is_empty():
		return false

	var model: Node3D = _instantiate_glb(resolved_path)
	if model == null:
		return false

	# Permanently remove any prior visual or fallback capsule/cylinder rig.
	_clear_current_visual()
	_purge_parent_fallback_meshes()

	_visual_carrier = Node3D.new()
	_visual_carrier.name = "CharacterVisualCarrier"
	_visual_carrier.visible = true
	_base_carrier_y = -float(entry.get("sole_offset_y", 0.0))
	_visual_carrier.position = Vector3(0.0, _base_carrier_y, 0.0)
	add_child(_visual_carrier)

	_model_root = model
	_model_root.visible = true
	_model_root.position = Vector3.ZERO
	_visual_carrier.add_child(_model_root)

	# Guarantee matte PBR (roughness >= 0.72, metallic = 0.0, zero plastic glare).
	_sanitize_character_materials(_model_root)

	_active_character_id = String(entry.get("id", target_id))
	_active_display_name = String(entry.get("display_name", target_id.capitalize()))

	var skeletons: Array[Node] = _model_root.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_skeleton = skeletons[0] as Skeleton3D
		if bool(entry.get("use_rokoko", false)) and _setup_rokoko_clip_bridge(_model_root, _skeleton):
			_rig_mode = "rokoko_skeletal"
		else:
			_rig_mode = "rokoko_skeletal"
			_try_attach_embedded_clip_bridge(_model_root)
	else:
		_rig_mode = "articulated_glb"
		_setup_articulated_glb_pivots(_model_root, float(entry.get("height", 1.80)))

	reset_pose()
	character_loaded.emit(_active_character_id, _active_display_name, _rig_mode)
	return true


## Resets transient procedural offsets (e.g., after teleport_to or vehicle exit).
func reset_pose() -> void:
	_land_impact_strength = 0.0
	_roll_progress = 0.0
	_interact_progress = 0.0
	_strafe_dir = 0.0
	_driving_steer = 0.0
	_smoothed_pitch = 0.0
	_smoothed_yaw = 0.0
	_smoothed_roll = 0.0
	_smoothed_y_offset = 0.0
	_smoothed_scale = Vector3.ONE
	_last_state = "idle"
	if is_instance_valid(_visual_carrier):
		_visual_carrier.visible = true
		_visual_carrier.position = Vector3(0.0, _base_carrier_y, 0.0)
		_visual_carrier.rotation = Vector3.ZERO
		_visual_carrier.scale = Vector3.ONE
	if is_instance_valid(_model_root):
		_model_root.visible = true
		_model_root.position = Vector3.ZERO


## Triggers a landing squash impulse scaled by downward impact speed (m/s).
func notify_landed(impact_speed_mps: float) -> void:
	_land_impact_strength = clampf(impact_speed_mps / 10.0, 0.25, 1.0)


## Sets normalized [0..1] progress for landing roll, interact gesture, strafe
## direction (-1..+1), and vehicle steering (-1..+1) from V4PlayerController.
func set_v4_motion_params(
	roll_progress: float,
	interact_progress: float,
	strafe_dir: float,
	driving_steer: float
) -> void:
	_roll_progress = clampf(roll_progress, 0.0, 1.0)
	_interact_progress = clampf(interact_progress, 0.0, 1.0)
	_strafe_dir = clampf(strafe_dir, -1.0, 1.0)
	_driving_steer = clampf(driving_steer, -1.0, 1.0)


## Called every physics frame by V4PlayerController to drive animations.
func update_locomotion(
	delta: float,
	state: String,
	planar_speed: float,
	vertical_velocity: float,
	turn_rate: float,
	walk_speed: float,
	sprint_speed: float
) -> void:
	if not is_instance_valid(_visual_carrier):
		return

	# V3/V4 invariant: Freya & all characters NEVER disappear and NEVER drift in X/Z.
	_visual_carrier.visible = true
	_visual_carrier.position.x = 0.0
	_visual_carrier.position.z = 0.0
	if is_instance_valid(_model_root):
		_model_root.visible = true
		_model_root.position = Vector3.ZERO

	_idle_time += delta
	_last_state = state

	var stride_rate: float = 0.0
	match state:
		"walk":
			stride_rate = clampf(planar_speed / maxf(walk_speed, 0.1), 0.35, 1.4) * 6.4
		"crouch_walk":
			stride_rate = clampf(planar_speed / maxf(walk_speed, 0.1), 0.25, 1.0) * 5.2
		"run":
			stride_rate = clampf(planar_speed / maxf(sprint_speed, 0.1), 0.75, 1.35) * 11.4
		"strafe":
			stride_rate = clampf(planar_speed / maxf(walk_speed, 0.1), 0.4, 1.35) * 7.2
		"turn_left", "turn_right":
			stride_rate = 5.0
	_stride_phase = fmod(_stride_phase + delta * stride_rate, TAU)

	if _rig_mode == "rokoko_skeletal":
		_update_rokoko_skeletal(delta, state, planar_speed, vertical_velocity, turn_rate)
	else:
		_update_articulated_rig(delta, state, planar_speed, vertical_velocity, turn_rate, walk_speed, sprint_speed)


# -----------------------------------------------------------------------------
# Rokoko / Skeletal Animation Update (Freya & skeletal GLBs)
# -----------------------------------------------------------------------------
func _update_rokoko_skeletal(
	delta: float,
	state: String,
	planar_speed: float,
	vertical_velocity: float,
	turn_rate: float
) -> void:
	var target_pitch: float = 0.0
	var target_yaw: float = 0.0
	var target_roll: float = 0.0
	var target_y_offset: float = 0.0
	var target_scale: Vector3 = Vector3.ONE

	match state:
		"idle":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_ground_speed(0.0)
			# Subtle breathing & weight-shift sway
			var breath: float = sin(_idle_time * 2.0)
			var weight_shift: float = sin(_idle_time * 0.75)
			target_y_offset = ROKOKO_IDLE_GROUND_OFFSET_Y + breath * 0.004
			target_pitch = breath * 0.010
			target_roll = weight_shift * 0.018
			target_yaw = sin(_idle_time * 0.45) * 0.03
		"walk":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_ground_speed(planar_speed)
			target_pitch = 0.04
			target_roll = clampf(-turn_rate * 0.035, -0.08, 0.08)
			target_y_offset = absf(sin(_stride_phase)) * 0.018
		"run":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_sprint_speed(planar_speed)
			target_pitch = 0.24
			target_roll = clampf(-turn_rate * 0.055, -0.14, 0.14)
			target_y_offset = absf(sin(_stride_phase)) * 0.055 - 0.025
		"slide":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_slide_pose()
			target_pitch = -0.68
			target_roll = clampf(-turn_rate * 0.06, -0.16, 0.16) + 0.16
			target_y_offset = -0.42
			target_scale = Vector3(1.04, 0.88, 1.04)
		"crouch":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_idle_pose(0.14)
			target_pitch = 0.20 + sin(_idle_time * 1.8) * 0.01
			target_y_offset = -0.22
			target_scale = Vector3(1.04, 0.89, 1.04)
		"crouch_walk":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_crouch_walk_speed(planar_speed)
			target_pitch = 0.24
			target_roll = clampf(-turn_rate * 0.03, -0.06, 0.06)
			target_y_offset = -0.24 + absf(sin(_stride_phase)) * 0.016
			target_scale = Vector3(1.04, 0.89, 1.04)
		"jump_takeoff":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_idle_pose(0.08)
			target_pitch = 0.16
			target_y_offset = -0.075
			target_scale = Vector3(1.06, 0.89, 1.06)
		"air":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_air_pose()
			var ascent_ratio: float = clampf(vertical_velocity / 6.0, -1.0, 1.0)
			target_pitch = lerpf(0.16, -0.10, (ascent_ratio + 1.0) * 0.5)
			target_y_offset = 0.03
			target_scale = Vector3(0.97, 1.04, 0.97)
		"land":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_idle_pose(0.10)
			var squash: float = 0.12 * _land_impact_strength
			target_pitch = 0.14 * _land_impact_strength
			target_y_offset = -0.09 * _land_impact_strength
			target_scale = Vector3(1.0 + squash * 0.6, 1.0 - squash, 1.0 + squash * 0.6)
		"land_roll":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_roll_pose()
			# Expressive forward tuck-and-roll arc without leaving pawn origin
			var arc: float = sin(_roll_progress * PI)
			target_pitch = _roll_progress * TAU
			target_roll = arc * 0.22
			target_y_offset = -0.34 * arc
			target_scale = Vector3(1.05, 1.0 - 0.18 * arc, 1.05)
		"strafe":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_strafe_speed(planar_speed)
			target_pitch = 0.06
			target_yaw = -_strafe_dir * 0.24
			target_roll = -_strafe_dir * 0.11
			target_y_offset = absf(sin(_stride_phase)) * 0.022 - 0.015
		"turn_left":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_strafe_speed(0.9)
			target_yaw = 0.18 * sin(_stride_phase)
			target_roll = -0.06
			target_y_offset = -0.015
		"turn_right":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_strafe_speed(0.9)
			target_yaw = -0.18 * sin(_stride_phase)
			target_roll = 0.06
			target_y_offset = -0.015
		"interact":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_idle_pose(0.10)
			var reach: float = sin(_interact_progress * PI)
			target_pitch = 0.14 * reach
			target_yaw = -0.10 * reach
			target_y_offset = ROKOKO_IDLE_GROUND_OFFSET_Y - 0.03 * reach
		"driving":
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_driving_pose()
			# Seated silhouette inside cabin, banking gently with steering
			target_pitch = -0.12
			target_yaw = _driving_steer * 0.16
			target_roll = -_driving_steer * 0.08
			target_y_offset = -0.46
			target_scale = Vector3(0.96, 0.84, 0.96)
		_:
			if _clip_bridge != null and _clip_bridge.is_configured():
				_clip_bridge.apply_ground_speed(planar_speed)

	var blend: float = clampf(delta * 14.0, 0.0, 1.0)
	if state == "land_roll":
		# Drive roll angle directly so it completes a crisp 360° forward flip.
		_smoothed_pitch = target_pitch
	else:
		_smoothed_pitch = lerp_angle(_smoothed_pitch, target_pitch, blend)
	_smoothed_yaw = lerpf(_smoothed_yaw, target_yaw, blend)
	_smoothed_roll = lerpf(_smoothed_roll, target_roll, blend)
	_smoothed_y_offset = lerpf(_smoothed_y_offset, target_y_offset, blend)
	_smoothed_scale = _smoothed_scale.lerp(target_scale, blend)

	_visual_carrier.position = Vector3(0.0, _base_carrier_y + _smoothed_y_offset, 0.0)
	_visual_carrier.rotation = Vector3(_smoothed_pitch, _smoothed_yaw, _smoothed_roll)
	_visual_carrier.scale = _smoothed_scale


# -----------------------------------------------------------------------------
# Articulated GLB & Stylized Rig Procedural Animation Update
# -----------------------------------------------------------------------------
func _update_articulated_rig(
	delta: float,
	state: String,
	planar_speed: float,
	vertical_velocity: float,
	turn_rate: float,
	walk_speed: float,
	sprint_speed: float
) -> void:
	var blend: float = clampf(delta * 14.0, 0.0, 1.0)

	var pelvis_y: float = _pelvis_base_y
	var pelvis_pitch: float = 0.0
	var pelvis_yaw: float = 0.0
	var pelvis_roll: float = 0.0
	var torso_pitch: float = 0.0
	var torso_yaw: float = 0.0
	var head_pitch: float = 0.0
	var head_yaw: float = 0.0
	var leg_l_pitch: float = 0.0
	var leg_r_pitch: float = 0.0
	var leg_l_roll: float = 0.0
	var leg_r_roll: float = 0.0
	var arm_l_pitch: float = 0.0
	var arm_r_pitch: float = 0.0
	var arm_l_roll: float = 0.04
	var arm_r_roll: float = -0.04
	var carrier_scale: Vector3 = Vector3.ONE

	match state:
		"idle":
			var breath: float = sin(_idle_time * 2.1)
			var weight_shift: float = sin(_idle_time * 0.78)
			pelvis_y = _pelvis_base_y + breath * 0.009
			pelvis_roll = weight_shift * 0.024
			pelvis_yaw = weight_shift * 0.03
			torso_pitch = breath * 0.020
			torso_yaw = -weight_shift * 0.025
			head_yaw = sin(_idle_time * 0.62) * 0.075
			head_pitch = -breath * 0.015 + sin(_idle_time * 0.42) * 0.02
			arm_l_pitch = sin(_idle_time * 1.4) * 0.035
			arm_r_pitch = -sin(_idle_time * 1.4) * 0.035
			arm_l_roll = 0.055 + breath * 0.012
			arm_r_roll = -0.055 - breath * 0.012

		"walk":
			var speed_ratio: float = clampf(planar_speed / maxf(walk_speed, 0.1), 0.25, 1.3)
			var swing: float = sin(_stride_phase)
			var bob: float = absf(cos(_stride_phase))
			pelvis_y = _pelvis_base_y + bob * 0.035 * speed_ratio - 0.012
			pelvis_roll = swing * 0.035 * speed_ratio + clampf(-turn_rate * 0.03, -0.07, 0.07)
			torso_pitch = 0.07 * speed_ratio
			torso_yaw = -swing * 0.09 * speed_ratio
			head_pitch = -0.04 * speed_ratio
			leg_l_pitch = swing * 0.56 * speed_ratio
			leg_r_pitch = -swing * 0.56 * speed_ratio
			arm_l_pitch = -swing * 0.44 * speed_ratio
			arm_r_pitch = swing * 0.44 * speed_ratio
			arm_l_roll = 0.06
			arm_r_roll = -0.06

		"run":
			var sprint_ratio: float = clampf(planar_speed / maxf(sprint_speed, 0.1), 0.7, 1.25)
			var swing: float = sin(_stride_phase)
			var bounce: float = absf(cos(_stride_phase))
			pelvis_y = _pelvis_base_y + bounce * 0.085 * sprint_ratio - 0.045
			pelvis_pitch = 0.09 * sprint_ratio
			pelvis_roll = swing * 0.055 * sprint_ratio + clampf(-turn_rate * 0.055, -0.14, 0.14)
			torso_pitch = 0.26 * sprint_ratio
			torso_yaw = -swing * 0.18 * sprint_ratio
			head_pitch = -0.18 * sprint_ratio
			leg_l_pitch = swing * 0.96 * sprint_ratio
			leg_r_pitch = -swing * 0.96 * sprint_ratio
			arm_l_pitch = -swing * 0.92 * sprint_ratio - 0.22
			arm_r_pitch = swing * 0.92 * sprint_ratio - 0.22
			arm_l_roll = 0.14
			arm_r_roll = -0.14

		"slide":
			pelvis_y = _pelvis_base_y - 0.52
			pelvis_pitch = -0.58
			pelvis_roll = 0.18 + clampf(-turn_rate * 0.05, -0.12, 0.12)
			torso_pitch = -0.18
			torso_yaw = 0.24
			head_pitch = 0.55
			head_yaw = -0.18
			leg_l_pitch = -0.95
			leg_r_pitch = 0.62
			arm_l_pitch = -0.55
			arm_r_pitch = 0.65
			arm_l_roll = 0.34
			arm_r_roll = -0.42
			carrier_scale = Vector3(1.04, 0.92, 1.04)

		"crouch":
			var breath: float = sin(_idle_time * 1.9)
			pelvis_y = _pelvis_base_y - 0.26 + breath * 0.006
			pelvis_pitch = 0.14
			torso_pitch = 0.24 + breath * 0.012
			head_pitch = -0.26
			head_yaw = sin(_idle_time * 0.6) * 0.045
			leg_l_pitch = -0.32
			leg_r_pitch = 0.22
			arm_l_pitch = -0.26
			arm_r_pitch = -0.22
			arm_l_roll = 0.14
			arm_r_roll = -0.14
			carrier_scale = Vector3(1.04, 0.90, 1.04)

		"crouch_walk":
			var c_ratio: float = clampf(planar_speed / maxf(walk_speed, 0.1), 0.25, 0.85)
			var swing: float = sin(_stride_phase)
			var bob: float = absf(cos(_stride_phase))
			pelvis_y = _pelvis_base_y - 0.28 + bob * 0.022 * c_ratio
			pelvis_pitch = 0.16
			pelvis_roll = swing * 0.045 * c_ratio
			torso_pitch = 0.28
			torso_yaw = -swing * 0.10 * c_ratio
			head_pitch = -0.28
			leg_l_pitch = swing * 0.48 * c_ratio - 0.12
			leg_r_pitch = -swing * 0.48 * c_ratio - 0.12
			arm_l_pitch = -swing * 0.32 * c_ratio - 0.24
			arm_r_pitch = swing * 0.32 * c_ratio - 0.24
			arm_l_roll = 0.16
			arm_r_roll = -0.16
			carrier_scale = Vector3(1.04, 0.90, 1.04)

		"jump_takeoff":
			pelvis_y = _pelvis_base_y - 0.14
			pelvis_pitch = 0.14
			torso_pitch = 0.22
			head_pitch = -0.16
			leg_l_pitch = -0.35
			leg_r_pitch = 0.22
			arm_l_pitch = 0.45
			arm_r_pitch = 0.45
			arm_l_roll = 0.16
			arm_r_roll = -0.16
			carrier_scale = Vector3(1.06, 0.89, 1.06)

		"air":
			var ascent: float = clampf(vertical_velocity / 6.0, -1.0, 1.0)
			pelvis_y = _pelvis_base_y + 0.04
			pelvis_pitch = lerpf(0.14, -0.08, (ascent + 1.0) * 0.5)
			torso_pitch = lerpf(0.18, -0.06, (ascent + 1.0) * 0.5)
			head_pitch = lerpf(-0.10, 0.08, (ascent + 1.0) * 0.5)
			leg_l_pitch = lerpf(-0.42, -0.68, (ascent + 1.0) * 0.5)
			leg_r_pitch = lerpf(0.28, 0.18, (ascent + 1.0) * 0.5)
			arm_l_pitch = lerpf(-0.62, -0.95, (ascent + 1.0) * 0.5)
			arm_r_pitch = lerpf(-0.48, -0.78, (ascent + 1.0) * 0.5)
			arm_l_roll = 0.36
			arm_r_roll = -0.36
			carrier_scale = Vector3(0.96, 1.05, 0.96)

		"land":
			var k: float = _land_impact_strength
			pelvis_y = _pelvis_base_y - 0.14 * k
			pelvis_pitch = 0.12 * k
			torso_pitch = 0.22 * k
			head_pitch = -0.15 * k
			leg_l_pitch = -0.26 * k
			leg_r_pitch = 0.20 * k
			arm_l_pitch = 0.24 * k
			arm_r_pitch = 0.24 * k
			arm_l_roll = 0.22 * k
			arm_r_roll = -0.22 * k
			var sq: float = 0.12 * k
			carrier_scale = Vector3(1.0 + sq * 0.65, 1.0 - sq, 1.0 + sq * 0.65)

		"land_roll":
			var arc: float = sin(_roll_progress * PI)
			pelvis_y = _pelvis_base_y - 0.38 * arc
			pelvis_pitch = _roll_progress * TAU
			pelvis_roll = 0.22 * arc
			torso_pitch = 0.45 * arc
			head_pitch = 0.35 * arc
			leg_l_pitch = -0.95 * arc
			leg_r_pitch = -0.82 * arc
			arm_l_pitch = -0.85 * arc
			arm_r_pitch = -0.85 * arc
			arm_l_roll = 0.28 * arc
			arm_r_roll = -0.28 * arc
			carrier_scale = Vector3(1.04, 1.0 - 0.14 * arc, 1.04)

		"strafe":
			var step: float = sin(_stride_phase)
			var bob: float = absf(cos(_stride_phase))
			pelvis_y = _pelvis_base_y + bob * 0.028 - 0.03
			pelvis_yaw = -_strafe_dir * 0.28
			pelvis_roll = -_strafe_dir * 0.09
			torso_pitch = 0.09
			torso_yaw = _strafe_dir * 0.22
			head_yaw = _strafe_dir * 0.08
			leg_l_pitch = step * 0.24
			leg_r_pitch = -step * 0.24
			leg_l_roll = maxf(0.0, step * _strafe_dir) * 0.34
			leg_r_roll = -maxf(0.0, -step * _strafe_dir) * 0.34
			arm_l_pitch = -0.22 - step * 0.16
			arm_r_pitch = -0.22 + step * 0.16
			arm_l_roll = 0.18
			arm_r_roll = -0.18

		"turn_left", "turn_right":
			var dir_sign: float = 1.0 if state == "turn_left" else -1.0
			var step: float = sin(_stride_phase)
			pelvis_y = _pelvis_base_y - 0.02 + absf(step) * 0.016
			pelvis_yaw = dir_sign * 0.18 * step
			torso_yaw = dir_sign * 0.26
			head_yaw = dir_sign * 0.32
			leg_l_pitch = step * 0.22
			leg_r_pitch = -step * 0.22
			arm_l_pitch = -step * 0.18
			arm_r_pitch = step * 0.18
			arm_l_roll = 0.10
			arm_r_roll = -0.10

		"interact":
			var reach: float = sin(_interact_progress * PI)
			pelvis_y = _pelvis_base_y - 0.04 * reach
			torso_pitch = 0.16 * reach
			torso_yaw = -0.18 * reach
			head_pitch = 0.10 * reach
			head_yaw = 0.10 * reach
			arm_r_pitch = -1.15 * reach
			arm_r_roll = -0.14 * reach
			arm_l_pitch = -0.18 * reach
			arm_l_roll = 0.12

		"driving":
			# Expressive seated driving pose gripping the steering wheel
			pelvis_y = _pelvis_base_y - 0.44
			pelvis_pitch = -0.06
			torso_pitch = -0.12
			torso_yaw = _driving_steer * 0.12
			head_pitch = 0.05
			head_yaw = _driving_steer * 0.22
			leg_l_pitch = -1.32
			leg_r_pitch = -1.26
			leg_l_roll = 0.06
			leg_r_roll = -0.06
			arm_l_pitch = -1.08 + _driving_steer * 0.24
			arm_r_pitch = -1.08 - _driving_steer * 0.24
			arm_l_roll = 0.14 - _driving_steer * 0.08
			arm_r_roll = -0.14 - _driving_steer * 0.08
			carrier_scale = Vector3(0.96, 0.94, 0.96)

	if is_instance_valid(_pelvis_pivot):
		_pelvis_pivot.position.y = lerpf(_pelvis_pivot.position.y, pelvis_y, blend)
		if state == "land_roll":
			_pelvis_pivot.rotation.x = pelvis_pitch
		else:
			_pelvis_pivot.rotation.x = lerp_angle(_pelvis_pivot.rotation.x, pelvis_pitch, blend)
		_pelvis_pivot.rotation.y = lerpf(_pelvis_pivot.rotation.y, pelvis_yaw, blend)
		_pelvis_pivot.rotation.z = lerpf(_pelvis_pivot.rotation.z, pelvis_roll, blend)
	if is_instance_valid(_torso_pivot):
		_torso_pivot.rotation.x = lerpf(_torso_pivot.rotation.x, torso_pitch, blend)
		_torso_pivot.rotation.y = lerpf(_torso_pivot.rotation.y, torso_yaw, blend)
	if is_instance_valid(_head_pivot):
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, head_pitch, blend)
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, head_yaw, blend)
	if is_instance_valid(_leg_l_pivot):
		_leg_l_pivot.rotation.x = lerpf(_leg_l_pivot.rotation.x, leg_l_pitch, blend)
		_leg_l_pivot.rotation.z = lerpf(_leg_l_pivot.rotation.z, leg_l_roll, blend)
	if is_instance_valid(_leg_r_pivot):
		_leg_r_pivot.rotation.x = lerpf(_leg_r_pivot.rotation.x, leg_r_pitch, blend)
		_leg_r_pivot.rotation.z = lerpf(_leg_r_pivot.rotation.z, leg_r_roll, blend)
	if is_instance_valid(_arm_l_pivot):
		_arm_l_pivot.rotation.x = lerpf(_arm_l_pivot.rotation.x, arm_l_pitch, blend)
		_arm_l_pivot.rotation.z = lerpf(_arm_l_pivot.rotation.z, arm_l_roll, blend)
	if is_instance_valid(_arm_r_pivot):
		_arm_r_pivot.rotation.x = lerpf(_arm_r_pivot.rotation.x, arm_r_pitch, blend)
		_arm_r_pivot.rotation.z = lerpf(_arm_r_pivot.rotation.z, arm_r_roll, blend)

	_smoothed_scale = _smoothed_scale.lerp(carrier_scale, blend)
	_visual_carrier.scale = _smoothed_scale


# -----------------------------------------------------------------------------
# Rokoko ClipBridge Wiring + Root-Motion Translation Stripping/Clamping
# -----------------------------------------------------------------------------
func _setup_rokoko_clip_bridge(model: Node3D, skeleton: Skeleton3D) -> bool:
	var idle_clip: Animation = _load_validated_rokoko_clip(ROKOKO_IDLE_PATH, model, skeleton)
	var walk_clip: Animation = _load_validated_rokoko_clip(ROKOKO_WALK_PATH, model, skeleton)
	if idle_clip == null or walk_clip == null:
		return false

	_anim_player = AnimationPlayer.new()
	_anim_player.name = "RokokoAnimationPlayer"
	_anim_player.root_node = NodePath("..")
	model.add_child(_anim_player)

	var library := AnimationLibrary.new()
	library.add_animation(&"idle", idle_clip)
	library.add_animation(&"walk", walk_clip)
	_anim_player.add_animation_library(&"rokoko", library)

	_clip_bridge = ClipBridge.new()
	if not _clip_bridge.configure(_anim_player, &"rokoko/idle", &"rokoko/walk", ROKOKO_AUTHORED_STRIDE_MPS):
		_clip_bridge = null
		return false

	_clip_bridge.apply_idle_pose(0.0)
	return true


func _load_validated_rokoko_clip(res_path: String, model: Node3D, skeleton: Skeleton3D) -> Animation:
	if not ResourceLoader.exists(res_path) and not FileAccess.file_exists(res_path):
		return null
	var clip: Animation = ResourceLoader.load(res_path, "Animation") as Animation
	if clip == null or clip.length <= 0.0:
		return null

	var working_clip: Animation = clip.duplicate() as Animation
	if working_clip == null:
		return null
	if working_clip.loop_mode == Animation.LOOP_NONE:
		working_clip.loop_mode = Animation.LOOP_LINEAR

	var valid_tracks: int = 0
	for i: int in range(working_clip.get_track_count()):
		var track_path: NodePath = working_clip.track_get_path(i)
		var target_node: Node = model.get_node_or_null(NodePath(track_path.get_concatenated_names()))
		if target_node == skeleton and track_path.get_subname_count() == 1:
			if skeleton.find_bone(track_path.get_subname(0)) >= 0:
				valid_tracks += 1
		if working_clip.track_get_type(i) == Animation.TYPE_POSITION_3D:
			_clamp_root_position_track(working_clip, i)
	if valid_tracks == 0:
		return null
	return working_clip


## Locks X/Z translation of a 3D position track to key 0 (zero horizontal root
## drift) and clamps Y variation to subtle vertical stride bob.
func _clamp_root_position_track(clip: Animation, track_idx: int) -> void:
	var key_count: int = clip.track_get_key_count(track_idx)
	if key_count <= 0:
		return
	var base_pos: Vector3 = clip.track_get_key_value(track_idx, 0)
	for k: int in range(key_count):
		var key_pos: Vector3 = clip.track_get_key_value(track_idx, k)
		var clamped_y: float = clampf(key_pos.y, base_pos.y - MAX_ROOT_BOB_Y, base_pos.y + MAX_ROOT_BOB_Y)
		clip.track_set_key_value(track_idx, k, Vector3(base_pos.x, clamped_y, base_pos.z))


func _try_attach_embedded_clip_bridge(model: Node3D) -> void:
	var players: Array[Node] = model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	var player: AnimationPlayer = players[0] as AnimationPlayer
	var idle_name: StringName = &""
	var walk_name: StringName = &""
	for anim_name: StringName in player.get_animation_list():
		var lower: String = String(anim_name).to_lower()
		if idle_name == &"" and lower.contains("idle"):
			idle_name = anim_name
		elif walk_name == &"" and lower.contains("walk"):
			walk_name = anim_name
	if idle_name != &"" and walk_name != &"":
		var bridge := ClipBridge.new()
		if bridge.configure(player, idle_name, walk_name, ROKOKO_AUTHORED_STRIDE_MPS):
			_anim_player = player
			_clip_bridge = bridge
			_clip_bridge.apply_idle_pose(0.0)


# -----------------------------------------------------------------------------
# Material Anti-Glare Sanitization (Matte PBR: roughness >= 0.72, metallic 0.0)
# -----------------------------------------------------------------------------
func _sanitize_character_materials(root: Node) -> void:
	if root == null:
		return
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for node: Node in meshes:
		var mesh_inst: MeshInstance3D = node as MeshInstance3D
		if mesh_inst == null:
			continue
		if mesh_inst.material_override is BaseMaterial3D:
			mesh_inst.material_override = _sanitize_base_material(mesh_inst.material_override as BaseMaterial3D)
		if mesh_inst.mesh == null:
			continue
		var surface_count: int = mesh_inst.mesh.get_surface_count()
		for surf_idx: int in range(surface_count):
			var mat: Material = mesh_inst.get_surface_override_material(surf_idx)
			if mat == null:
				mat = mesh_inst.mesh.surface_get_material(surf_idx)
			if mat is BaseMaterial3D:
				mesh_inst.set_surface_override_material(surf_idx, _sanitize_base_material(mat as BaseMaterial3D))


func _sanitize_base_material(source_mat: BaseMaterial3D) -> BaseMaterial3D:
	var clean_mat: BaseMaterial3D = source_mat.duplicate() as BaseMaterial3D
	if clean_mat == null:
		return source_mat
	clean_mat.roughness = clampf(clean_mat.roughness, 0.72, 0.92)
	clean_mat.metallic = 0.0
	clean_mat.metallic_specular = 0.18
	clean_mat.clearcoat_enabled = false
	clean_mat.rim_enabled = false
	return clean_mat


## Permanently removes any legacy fallback capsule/cylinder mesh on the parent
## CharacterBody3D so it can never reappear during any locomotion state.
func _purge_parent_fallback_meshes() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	for legacy_name: String in ["Body", "FacingNub", "FallbackCapsule", "FallbackMesh", "CylinderFallback"]:
		var legacy: Node = parent_node.get_node_or_null(NodePath(legacy_name))
		if legacy != null and legacy != self:
			if legacy is Node3D:
				(legacy as Node3D).visible = false
			parent_node.remove_child(legacy)
			legacy.queue_free()


# -----------------------------------------------------------------------------
# Articulated Multi-Part GLB Pivot Rig Builder (Munashe, Tariro, Gary)
# -----------------------------------------------------------------------------
func _setup_articulated_glb_pivots(model: Node3D, char_height: float) -> void:
	var scale_h: float = char_height / 1.80
	_pelvis_base_y = 0.94 * scale_h

	_pelvis_pivot = Node3D.new()
	_pelvis_pivot.name = "PelvisPivot"
	_pelvis_pivot.position = Vector3(0.0, _pelvis_base_y, 0.0)
	_visual_carrier.add_child(_pelvis_pivot)

	_torso_pivot = Node3D.new()
	_torso_pivot.name = "TorsoPivot"
	_torso_pivot.position = Vector3(0.0, 0.06 * scale_h, 0.0)
	_pelvis_pivot.add_child(_torso_pivot)

	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.54 * scale_h, 0.0)
	_torso_pivot.add_child(_head_pivot)

	_arm_l_pivot = Node3D.new()
	_arm_l_pivot.name = "ArmLPivot"
	_arm_l_pivot.position = Vector3(0.20 * scale_h, 0.44 * scale_h, 0.0)
	_torso_pivot.add_child(_arm_l_pivot)

	_arm_r_pivot = Node3D.new()
	_arm_r_pivot.name = "ArmRPivot"
	_arm_r_pivot.position = Vector3(-0.20 * scale_h, 0.44 * scale_h, 0.0)
	_torso_pivot.add_child(_arm_r_pivot)

	_leg_l_pivot = Node3D.new()
	_leg_l_pivot.name = "LegLPivot"
	_leg_l_pivot.position = Vector3(0.10 * scale_h, -0.02 * scale_h, 0.0)
	_pelvis_pivot.add_child(_leg_l_pivot)

	_leg_r_pivot = Node3D.new()
	_leg_r_pivot.name = "LegRPivot"
	_leg_r_pivot.position = Vector3(-0.10 * scale_h, -0.02 * scale_h, 0.0)
	_pelvis_pivot.add_child(_leg_r_pivot)

	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	for node: Node in meshes:
		var mesh_node: MeshInstance3D = node as MeshInstance3D
		if mesh_node == null:
			continue
		var target_pivot: Node3D = _classify_part_pivot(mesh_node.name.to_lower())
		mesh_node.reparent(target_pivot, true)


func _classify_part_pivot(part_name: String) -> Node3D:
	if (
		part_name.contains("_leg_l")
		or part_name.contains("_shoe_l")
		or part_name.contains("_boot_l")
		or part_name.contains("_cargo_pkt_l")
		or part_name.contains("_cargo_flap_l")
		or part_name.contains("_cargo_snap_l")
		or part_name.contains("_knee_pad_l")
	):
		return _leg_l_pivot
	if (
		part_name.contains("_leg_r")
		or part_name.contains("_shoe_r")
		or part_name.contains("_boot_r")
		or part_name.contains("_cargo_pkt_r")
		or part_name.contains("_cargo_flap_r")
		or part_name.contains("_cargo_snap_r")
		or part_name.contains("_knee_pad_r")
	):
		return _leg_r_pivot
	if (
		part_name.contains("_sleeve_l")
		or part_name.contains("_forearm_l")
		or part_name.contains("_cuff_l")
		or part_name.contains("_cuff_roll_l")
		or part_name.contains("_hand_l")
		or part_name.contains("_watch_")
		or part_name.contains("_bicep_pkt")
	):
		return _arm_l_pivot
	if (
		part_name.contains("_sleeve_r")
		or part_name.contains("_forearm_r")
		or part_name.contains("_cuff_r")
		or part_name.contains("_cuff_roll_r")
		or part_name.contains("_hand_r")
	):
		return _arm_r_pivot
	if (
		part_name.contains("_head")
		or part_name.contains("_neck")
		or part_name.contains("_nose")
		or part_name.contains("_lip")
		or part_name.contains("_eye")
		or part_name.contains("_brow")
		or part_name.contains("_ear")
		or part_name.contains("_hair")
		or part_name.contains("_beard")
		or part_name.contains("_braid")
		or part_name.contains("_bun")
		or part_name.contains("_cap_")
	):
		return _head_pivot
	if part_name.contains("_pelvis") or part_name.contains("_belt") or part_name.contains("_buckle"):
		return _pelvis_pivot
	return _torso_pivot


# -----------------------------------------------------------------------------
# Stylized Articulated Humanoid Fallback Rig (0-error Public Build Guarantee)
# -----------------------------------------------------------------------------
func _build_stylized_rig() -> void:
	_clear_current_visual()

	_active_character_id = "stylized"
	_active_display_name = "Munashe (Stylized)"
	_rig_mode = "stylized_rig"
	_base_carrier_y = 0.0
	_pelvis_base_y = 0.92

	_visual_carrier = Node3D.new()
	_visual_carrier.name = "CharacterVisualCarrier"
	_visual_carrier.visible = true
	add_child(_visual_carrier)
	_fallback_rig = _visual_carrier

	var mat_jacket := _make_material(Color(0.14, 0.16, 0.20), 0.82)
	var mat_accent := _make_material(Color(0.84, 0.56, 0.16), 0.76)
	var mat_pants := _make_material(Color(0.12, 0.15, 0.22), 0.88)
	var mat_skin := _make_material(Color(0.36, 0.22, 0.15), 0.78)
	var mat_shoe := _make_material(Color(0.92, 0.92, 0.94), 0.74)

	_pelvis_pivot = Node3D.new()
	_pelvis_pivot.name = "PelvisPivot"
	_pelvis_pivot.position = Vector3(0.0, _pelvis_base_y, 0.0)
	_visual_carrier.add_child(_pelvis_pivot)
	_add_capsule_part(_pelvis_pivot, "PelvisMesh", 0.16, 0.28, Vector3(0.0, 0.0, 0.0), mat_pants)

	_torso_pivot = Node3D.new()
	_torso_pivot.name = "TorsoPivot"
	_torso_pivot.position = Vector3(0.0, 0.06, 0.0)
	_pelvis_pivot.add_child(_torso_pivot)
	_add_capsule_part(_torso_pivot, "TorsoMesh", 0.19, 0.52, Vector3(0.0, 0.24, 0.0), mat_jacket)
	_add_box_part(_torso_pivot, "ChestStripe", Vector3(0.32, 0.06, 0.28), Vector3(0.0, 0.34, 0.03), mat_accent)

	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.52, 0.0)
	_torso_pivot.add_child(_head_pivot)
	_add_sphere_part(_head_pivot, "HeadMesh", 0.12, Vector3(0.0, 0.13, 0.0), mat_skin)
	_add_box_part(_head_pivot, "VisorAccent", Vector3(0.14, 0.035, 0.06), Vector3(0.0, 0.15, 0.10), mat_jacket)

	_arm_l_pivot = Node3D.new()
	_arm_l_pivot.name = "ArmLPivot"
	_arm_l_pivot.position = Vector3(0.24, 0.42, 0.0)
	_torso_pivot.add_child(_arm_l_pivot)
	_add_capsule_part(_arm_l_pivot, "ArmLMesh", 0.065, 0.56, Vector3(0.0, -0.26, 0.0), mat_jacket)
	_add_sphere_part(_arm_l_pivot, "HandLMesh", 0.055, Vector3(0.0, -0.56, 0.0), mat_skin)

	_arm_r_pivot = Node3D.new()
	_arm_r_pivot.name = "ArmRPivot"
	_arm_r_pivot.position = Vector3(-0.24, 0.42, 0.0)
	_torso_pivot.add_child(_arm_r_pivot)
	_add_capsule_part(_arm_r_pivot, "ArmRMesh", 0.065, 0.56, Vector3(0.0, -0.26, 0.0), mat_jacket)
	_add_sphere_part(_arm_r_pivot, "HandRMesh", 0.055, Vector3(0.0, -0.56, 0.0), mat_skin)

	_leg_l_pivot = Node3D.new()
	_leg_l_pivot.name = "LegLPivot"
	_leg_l_pivot.position = Vector3(0.11, -0.02, 0.0)
	_pelvis_pivot.add_child(_leg_l_pivot)
	_add_capsule_part(_leg_l_pivot, "LegLMesh", 0.085, 0.78, Vector3(0.0, -0.40, 0.0), mat_pants)
	_add_box_part(_leg_l_pivot, "ShoeLMesh", Vector3(0.12, 0.09, 0.24), Vector3(0.0, -0.84, 0.04), mat_shoe)

	_leg_r_pivot = Node3D.new()
	_leg_r_pivot.name = "LegRPivot"
	_leg_r_pivot.position = Vector3(-0.11, -0.02, 0.0)
	_pelvis_pivot.add_child(_leg_r_pivot)
	_add_capsule_part(_leg_r_pivot, "LegRMesh", 0.085, 0.78, Vector3(0.0, -0.40, 0.0), mat_pants)
	_add_box_part(_leg_r_pivot, "ShoeRMesh", Vector3(0.12, 0.09, 0.24), Vector3(0.0, -0.84, 0.04), mat_shoe)

	reset_pose()
	character_loaded.emit(_active_character_id, _active_display_name, _rig_mode)


# -----------------------------------------------------------------------------
# Asset Discovery & GLB Instantiation Helpers
# -----------------------------------------------------------------------------
func _scan_available_characters() -> void:
	_available_ids.clear()
	for entry: Dictionary in CHARACTER_ROSTER:
		var resolved: String = _resolve_first_existing_path(entry.get("paths", []))
		if not resolved.is_empty():
			_available_ids.append(String(entry.get("id", "")))


func _find_roster_entry(character_id: String) -> Dictionary:
	for entry: Dictionary in CHARACTER_ROSTER:
		if String(entry.get("id", "")) == character_id:
			return entry
	return {}


func _resolve_first_existing_path(paths: Variant) -> String:
	if not (paths is Array):
		return ""
	for candidate: Variant in paths:
		var path_str: String = String(candidate)
		if ResourceLoader.exists(path_str, "PackedScene"):
			return path_str
		if FileAccess.file_exists(path_str):
			return path_str
		var global_path: String = ProjectSettings.globalize_path(path_str)
		if FileAccess.file_exists(global_path):
			return path_str
	return ""


func _instantiate_glb(res_path: String) -> Node3D:
	if ResourceLoader.exists(res_path, "PackedScene"):
		var packed: PackedScene = ResourceLoader.load(res_path, "PackedScene") as PackedScene
		if packed != null:
			var inst: Node3D = packed.instantiate() as Node3D
			if inst != null:
				return inst

	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null

	var gltf_doc := GLTFDocument.new()
	var gltf_state := GLTFState.new()
	var err: Error = gltf_doc.append_from_file(abs_path, gltf_state)
	if err != OK:
		return null
	var scene_root: Node3D = gltf_doc.generate_scene(gltf_state) as Node3D
	return scene_root


func _clear_current_visual() -> void:
	_clip_bridge = null
	_anim_player = null
	_skeleton = null
	_model_root = null
	_pelvis_pivot = null
	_torso_pivot = null
	_head_pivot = null
	_arm_l_pivot = null
	_arm_r_pivot = null
	_leg_l_pivot = null
	_leg_r_pivot = null
	if is_instance_valid(_fallback_rig):
		_fallback_rig.visible = false
		if _fallback_rig.get_parent() == self:
			remove_child(_fallback_rig)
		_fallback_rig.queue_free()
	_fallback_rig = null
	if is_instance_valid(_visual_carrier):
		_visual_carrier.visible = false
		if _visual_carrier.get_parent() == self:
			remove_child(_visual_carrier)
		_visual_carrier.queue_free()
	_visual_carrier = null


func _make_material(albedo: Color, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = clampf(roughness, 0.72, 0.92)
	mat.metallic = 0.0
	mat.metallic_specular = 0.18
	mat.clearcoat_enabled = false
	mat.rim_enabled = false
	return mat


func _add_capsule_part(parent: Node3D, part_name: String, radius: float, height: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


func _add_box_part(parent: Node3D, part_name: String, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


func _add_sphere_part(parent: Node3D, part_name: String, radius: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
