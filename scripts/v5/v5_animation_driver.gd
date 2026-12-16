class_name V5AnimationDriver
extends Node3D
## =============================================================================
## No Way Home (V5) — GTA 6-Quality Full-Joint Humanoid Animation Driver
## -----------------------------------------------------------------------------
## Upgrades V4AnimationDriver with full-body biomechanical joint layering and
## multi-joint procedural curves across every humanoid bone:
##   - Pelvis (Hips / DEF-spine): vertical double-frequency bob, lateral weight
##     shift toward stance leg, pelvic list/drop (roll), and yaw rotation.
##   - Spine/Chest (Spine, Spine1, Spine2 / DEF-spine.001..003): counter-rotation
##     against pelvis, speed-proportional forward lean, idle breathing.
##   - Shoulders & Arms (Shoulder, Arm, ForeArm, Hand): clavicle roll/shrug,
##     out-of-phase shoulder swing, relaxed elbow bend (15-35 deg walk,
##     75-95 deg run), delayed wrist/hand follow-through.
##   - Legs & Feet (UpLeg, Leg, Foot, ToeBase): full hip flexion/extension,
##     swing knee flexion + heel-strike shock absorption, ankle
##     plantar/dorsiflexion + toe-off curl.
##   - Neck & Head (Neck, Head / DEF-spine.004..006): vestibular head
##     stabilization counteracting torso sway + subtle look-into-turn.
##
## Combines local Rokoko clips (approved_idle_link.tres, approved_walk_link.tres)
## with full-joint procedural layering in Idle/Walk, and drives 100% full-joint
## procedural biomechanics when clips are missing or during Run/Slide/Crouch/
## Jump/Air/Land/LandRoll/Strafe/Turn/Interact/Driving.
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

const BONE_CANDIDATES: Dictionary = {
	"hips": ["Hips", "DEF-spine", "mixamorig:Hips", "pelvis", "Pelvis"],
	"spine": ["Spine", "DEF-spine.001", "mixamorig:Spine", "spine_01"],
	"spine1": ["Spine1", "DEF-spine.002", "mixamorig:Spine1", "spine_02"],
	"spine2": ["Spine2", "DEF-spine.003", "mixamorig:Spine2", "spine_03", "Chest"],
	"neck": ["Neck", "DEF-spine.004", "mixamorig:Neck", "neck_01"],
	"neck1": ["DEF-spine.005"],
	"head": ["Head", "DEF-spine.006", "mixamorig:Head", "head"],
	"shoulder_l": ["LeftShoulder", "DEF-shoulder.L", "mixamorig:LeftShoulder", "clavicle_l"],
	"arm_l": ["LeftArm", "DEF-upper_arm.L", "mixamorig:LeftArm", "upperarm_l"],
	"forearm_l": ["LeftForeArm", "DEF-forearm.L", "mixamorig:LeftForeArm", "lowerarm_l"],
	"hand_l": ["LeftHand", "DEF-hand.L", "mixamorig:LeftHand", "hand_l"],
	"shoulder_r": ["RightShoulder", "DEF-shoulder.R", "mixamorig:RightShoulder", "clavicle_r"],
	"arm_r": ["RightArm", "DEF-upper_arm.R", "mixamorig:RightArm", "upperarm_r"],
	"forearm_r": ["RightForeArm", "DEF-forearm.R", "mixamorig:RightForeArm", "lowerarm_r"],
	"hand_r": ["RightHand", "DEF-hand.R", "mixamorig:RightHand", "hand_r"],
	"upleg_l": ["LeftUpLeg", "DEF-thigh.L", "mixamorig:LeftUpLeg", "thigh_l"],
	"leg_l": ["LeftLeg", "DEF-shin.L", "mixamorig:LeftLeg", "calf_l"],
	"foot_l": ["LeftFoot", "DEF-foot.L", "mixamorig:LeftFoot", "foot_l"],
	"toe_l": ["LeftToeBase", "DEF-toe.L", "mixamorig:LeftToeBase", "ball_l"],
	"upleg_r": ["RightUpLeg", "DEF-thigh.R", "mixamorig:RightUpLeg", "thigh_r"],
	"leg_r": ["RightLeg", "DEF-shin.R", "mixamorig:RightLeg", "calf_r"],
	"foot_r": ["RightFoot", "DEF-foot.R", "mixamorig:RightFoot", "foot_r"],
	"toe_r": ["RightToeBase", "DEF-toe.R", "mixamorig:RightToeBase", "ball_r"],
}


## ClipBridge drives Rokoko / embedded skeletal AnimationPlayer crossfades in
## manual advance mode so V5 procedural full-joint biomechanics layer cleanly
## on top without frame-order fighting.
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
		_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		return true

	func is_configured() -> bool:
		return is_instance_valid(_player)

	func advance(delta: float) -> void:
		if is_instance_valid(_player) and _player.is_playing():
			_player.advance(delta)

	func apply_ground_speed(metres_per_second: float) -> bool:
		if not is_instance_valid(_player) or not is_finite(metres_per_second) or metres_per_second < 0.0:
			return false
		var moving: bool = metres_per_second >= 0.12
		var clip: StringName = _walk if moving else _idle
		if _player.current_animation != clip or not _player.is_playing():
			_player.play(clip, 0.16)
		_player.speed_scale = clampf(metres_per_second / _stride_speed, 0.65, 1.55) if moving else 1.0
		return true

	func apply_idle_pose(blend_time: float = 0.16) -> bool:
		if not is_instance_valid(_player):
			return false
		if _player.current_animation != _idle or not _player.is_playing():
			_player.play(_idle, blend_time)
		_player.speed_scale = 1.0
		return true

	func apply_crouch_walk_speed(metres_per_second: float) -> bool:
		if not is_instance_valid(_player) or not is_finite(metres_per_second) or metres_per_second < 0.0:
			return false
		if _player.current_animation != _walk or not _player.is_playing():
			_player.play(_walk, 0.14)
		_player.speed_scale = clampf(metres_per_second / _stride_speed, 0.45, 0.90)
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

# Resolved full-joint bone map & rest-space caches for rig-agnostic biomechanics
var _bone_map: Dictionary = {}              # canonical_key -> int bone_idx
var _bone_rest_q: Dictionary = {}           # bone_idx -> Quaternion
var _bone_global_rest_q: Dictionary = {}    # bone_idx -> Quaternion
var _bone_rest_pos: Dictionary = {}         # bone_idx -> Vector3
var _bone_pose_cache: Dictionary = {}       # bone_idx -> Quaternion (smoothed output)
var _hips_pos_cache: Vector3 = Vector3.ZERO
var _skeleton_is_rigify: bool = false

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

	_sanitize_character_materials(_model_root)

	_active_character_id = String(entry.get("id", target_id))
	_active_display_name = String(entry.get("display_name", target_id.capitalize()))

	var skeletons: Array[Node] = _model_root.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_skeleton = skeletons[0] as Skeleton3D
		_cache_humanoid_bones(_skeleton)
		_rig_mode = "rokoko_skeletal"
		if bool(entry.get("use_rokoko", false)):
			if not _setup_rokoko_clip_bridge(_model_root, _skeleton):
				_try_attach_embedded_clip_bridge(_model_root)
		else:
			_try_attach_embedded_clip_bridge(_model_root)
	else:
		_rig_mode = "articulated_glb"
		_setup_articulated_glb_pivots(_model_root, float(entry.get("height", 1.80)))

	reset_pose()
	character_loaded.emit(_active_character_id, _active_display_name, _rig_mode)
	return true


## Returns resolved bone mapping dictionary (canonical_key -> bone_idx) for QA/tests.
func get_resolved_bone_map() -> Dictionary:
	return _bone_map.duplicate()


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
	if is_instance_valid(_skeleton):
		_skeleton.reset_bone_poses()
		for b_idx: int in _bone_rest_q.keys():
			_bone_pose_cache[b_idx] = _bone_rest_q[b_idx]
		var hips_idx: int = _bone_map.get("hips", -1)
		if hips_idx >= 0:
			_hips_pos_cache = _bone_rest_pos.get(hips_idx, Vector3.ZERO)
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

	# V3/V4/V5 invariant: Freya & all characters NEVER disappear and NEVER drift in X/Z.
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
			# Sync procedural phase rate to Rokoko authored walk cycle (1.1333s @ 1.15 m/s -> 5.544 rad/s)
			stride_rate = clampf(planar_speed / maxf(walk_speed, 0.1), 0.35, 1.4) * 5.65
		"crouch_walk":
			stride_rate = clampf(planar_speed / maxf(walk_speed, 0.1), 0.25, 1.0) * 5.0
		"run":
			stride_rate = clampf(planar_speed / maxf(sprint_speed, 0.1), 0.70, 1.35) * 10.8
		"strafe":
			stride_rate = clampf(planar_speed / maxf(walk_speed, 0.1), 0.4, 1.35) * 7.0
		"turn_left", "turn_right":
			stride_rate = 5.2
	_stride_phase = fmod(_stride_phase + delta * stride_rate, TAU)

	if _rig_mode == "rokoko_skeletal" and is_instance_valid(_skeleton):
		_update_full_joint_skeletal(delta, state, planar_speed, vertical_velocity, turn_rate, walk_speed, sprint_speed)
	else:
		_update_articulated_rig(delta, state, planar_speed, vertical_velocity, turn_rate, walk_speed, sprint_speed)


# -----------------------------------------------------------------------------
# V5 Full-Joint Skeletal Biomechanics (Clip Blend + Multi-Joint Layering)
# -----------------------------------------------------------------------------
func _update_full_joint_skeletal(
	delta: float,
	state: String,
	planar_speed: float,
	vertical_velocity: float,
	turn_rate: float,
	walk_speed: float,
	sprint_speed: float
) -> void:
	var has_clip: bool = _clip_bridge != null and _clip_bridge.is_configured()
	var clip_weight: float = 0.0

	if has_clip:
		match state:
			"idle":
				_clip_bridge.apply_idle_pose(0.18)
				clip_weight = 1.0
			"walk":
				_clip_bridge.apply_ground_speed(planar_speed)
				clip_weight = 1.0
			"crouch_walk":
				_clip_bridge.apply_crouch_walk_speed(planar_speed)
				clip_weight = 0.35
			"crouch":
				_clip_bridge.apply_idle_pose(0.16)
				clip_weight = 0.25
			_:
				# Run, Slide, Jump, Air, Land, LandRoll, Strafe, Turn, Interact, Driving:
				# 100% full-joint procedural biomechanical curves drive every bone.
				clip_weight = 0.0

		if clip_weight > 0.0:
			_skeleton.reset_bone_poses()
			_clip_bridge.advance(delta)

	# Compute model-space biomechanical targets for every joint
	# Vector3(pitch_x, yaw_y, roll_z) in radians
	var j := _compute_biomechanical_targets(
		state, planar_speed, vertical_velocity, turn_rate, walk_speed, sprint_speed
	)

	var bone_blend: float = clampf(delta * 16.0, 0.0, 1.0)
	if state == "land_roll" or state == "jump_takeoff" or delta >= 0.09:
		bone_blend = clampf(delta * 24.0, 0.0, 1.0)

	# 1. Pelvis (Hips) position (vertical bob + lateral weight shift toward stance leg)
	var hips_idx: int = _bone_map.get("hips", -1)
	if hips_idx >= 0:
		var base_hips_pos: Vector3 = _bone_rest_pos.get(hips_idx, Vector3.ZERO)
		var hips_offset: Vector3 = j.get("hips_offset", Vector3.ZERO)
		var target_hips_pos := base_hips_pos + hips_offset
		_hips_pos_cache = _hips_pos_cache.lerp(target_hips_pos, bone_blend)
		_skeleton.set_bone_pose_position(hips_idx, _hips_pos_cache)

	# 2. Apply rotations across all 22+ humanoid joints
	# Note: When clip_weight > 0 (idle/walk with .tres), bones already animated by the clip
	# receive clean biomechanical layering; unkeyed bones (spine.001..006, shoulders, toes)
	# and frozen DEF-spine receive full procedural motion.
	var layered_bones: Dictionary = {
		"hips": j.get("hips_rot", Vector3.ZERO),
		"spine": j.get("spine_rot", Vector3.ZERO),
		"spine1": j.get("spine1_rot", Vector3.ZERO),
		"spine2": j.get("spine2_rot", Vector3.ZERO),
		"neck": j.get("neck_rot", Vector3.ZERO),
		"neck1": j.get("neck1_rot", Vector3.ZERO),
		"head": j.get("head_rot", Vector3.ZERO),
		"shoulder_l": j.get("shoulder_l_rot", Vector3.ZERO),
		"arm_l": j.get("arm_l_rot", Vector3.ZERO),
		"forearm_l": j.get("forearm_l_rot", Vector3.ZERO),
		"hand_l": j.get("hand_l_rot", Vector3.ZERO),
		"shoulder_r": j.get("shoulder_r_rot", Vector3.ZERO),
		"arm_r": j.get("arm_r_rot", Vector3.ZERO),
		"forearm_r": j.get("forearm_r_rot", Vector3.ZERO),
		"hand_r": j.get("hand_r_rot", Vector3.ZERO),
		"upleg_l": j.get("upleg_l_rot", Vector3.ZERO),
		"leg_l": j.get("leg_l_rot", Vector3.ZERO),
		"foot_l": j.get("foot_l_rot", Vector3.ZERO),
		"toe_l": j.get("toe_l_rot", Vector3.ZERO),
		"upleg_r": j.get("upleg_r_rot", Vector3.ZERO),
		"leg_r": j.get("leg_r_rot", Vector3.ZERO),
		"foot_r": j.get("foot_r_rot", Vector3.ZERO),
		"toe_r": j.get("toe_r_rot", Vector3.ZERO),
	}

	for key: String in layered_bones.keys():
		var b_idx: int = _bone_map.get(key, -1)
		if b_idx < 0:
			continue
		var euler: Vector3 = layered_bones[key]
		var target_q: Quaternion = _compute_bone_target_quaternion(key, b_idx, euler, clip_weight, state)
		var prev_q: Quaternion = _bone_pose_cache.get(b_idx, _bone_rest_q.get(b_idx, Quaternion.IDENTITY))
		var smoothed_q: Quaternion = prev_q.slerp(target_q, bone_blend).normalized()
		_bone_pose_cache[b_idx] = smoothed_q
		_skeleton.set_bone_pose_rotation(b_idx, smoothed_q)

	# Keep carrier grounded and upright (zero whole-body robotic tilt; joints do the work!)
	var target_carrier_y: float = float(j.get("carrier_y_offset", 0.0))
	var target_carrier_pitch: float = float(j.get("carrier_pitch", 0.0))
	var target_carrier_roll: float = float(j.get("carrier_roll", 0.0))
	var target_scale: Vector3 = j.get("carrier_scale", Vector3.ONE)

	var carrier_blend: float = clampf(delta * 14.0, 0.0, 1.0)
	_smoothed_y_offset = lerpf(_smoothed_y_offset, target_carrier_y, carrier_blend)
	if state == "land_roll":
		_smoothed_pitch = target_carrier_pitch
	else:
		_smoothed_pitch = lerp_angle(_smoothed_pitch, target_carrier_pitch, carrier_blend)
	_smoothed_roll = lerpf(_smoothed_roll, target_carrier_roll, carrier_blend)
	_smoothed_scale = _smoothed_scale.lerp(target_scale, carrier_blend)

	_visual_carrier.position = Vector3(0.0, _base_carrier_y + _smoothed_y_offset, 0.0)
	_visual_carrier.rotation = Vector3(_smoothed_pitch, 0.0, _smoothed_roll)
	_visual_carrier.scale = _smoothed_scale


func _compute_bone_target_quaternion(
	key: String,
	bone_idx: int,
	model_euler: Vector3,
	clip_weight: float,
	state: String
) -> Quaternion:
	var rest_q: Quaternion = _bone_rest_q.get(bone_idx, Quaternion.IDENTITY)
	var global_rest_q: Quaternion = _bone_global_rest_q.get(bone_idx, Quaternion.IDENTITY)
	var local_delta_q: Quaternion
	if _skeleton_is_rigify and (key == "forearm_l" or key == "forearm_r"):
		# Rigify forearm bends forward around its local +X hinge axis (after upper-arm adduction)
		local_delta_q = Quaternion(Vector3.RIGHT, -model_euler.x).normalized()
	else:
		var model_delta_q := Quaternion.from_euler(model_euler)
		local_delta_q = (global_rest_q.inverse() * model_delta_q * global_rest_q).normalized()
	var proc_q: Quaternion = (rest_q * local_delta_q).normalized()

	if clip_weight <= 0.0:
		return proc_q

	# In walk, approved_walk_link.tres has a frozen DEF-spine with a baked yaw bias;
	# replace hips with clean procedural GTA-6 pelvis motion, and layer secondary
	# biomechanics on top of clip-driven limbs.
	if key == "hips" and state == "walk":
		return proc_q

	var clip_q: Quaternion = _skeleton.get_bone_pose_rotation(bone_idx)
	# For spine/neck/head/shoulders/toes in walk (not keyed in walk .tres), clip_q == rest_q,
	# so (clip_q * local_delta_q) applies the exact full procedural curve.
	# For clip-keyed limbs (arm/forearm/hand/thigh/shin/foot), layer subtle secondary
	# delta on top of the Rokoko pose!
	# Strip A-pose arm adduction when layering onto an active Rokoko clip (clip already
	# leaves A-pose; re-adding adduction pins arms straight down against the hips!).
	var layered_euler: Vector3 = model_euler
	if _skeleton_is_rigify:
		if key == "arm_l":
			layered_euler.z += 0.56
		elif key == "arm_r":
			layered_euler.z -= 0.56

	var layer_scale: float = 1.0
	if state == "walk":
		if key in ["arm_l", "arm_r"]:
			layer_scale = 0.78
		elif key in ["forearm_l", "forearm_r", "hand_l", "hand_r"]:
			layer_scale = 0.96
		elif key in ["upleg_l", "upleg_r", "leg_l", "leg_r", "foot_l", "foot_r"]:
			layer_scale = 0.38
	elif state == "idle":
		if key in ["forearm_l", "forearm_r", "hand_l", "hand_r"]:
			layer_scale = 0.65
		elif key in ["arm_l", "arm_r", "upleg_l", "upleg_r", "leg_l", "leg_r", "foot_l", "foot_r"]:
			layer_scale = 0.38

	var scaled_local_delta: Quaternion
	if _skeleton_is_rigify and (key == "forearm_l" or key == "forearm_r"):
		scaled_local_delta = Quaternion(Vector3.RIGHT, -layered_euler.x * layer_scale).normalized()
	else:
		var scaled_model_q := Quaternion.from_euler(layered_euler * layer_scale)
		scaled_local_delta = (global_rest_q.inverse() * scaled_model_q * global_rest_q).normalized()
	var layered_clip_q: Quaternion = (clip_q * scaled_local_delta).normalized()

	if clip_weight >= 0.999:
		return layered_clip_q
	return proc_q.slerp(layered_clip_q, clip_weight).normalized()


## Computes full-joint model-space Euler targets for all 15 locomotion states.
## Conventions in character model space (+X = Left, +Y = Up, +Z = Forward):
##   pitch (X): + = lean forward / knee bend / plantarflex; - = leg/arm swing forward / elbow flex / dorsiflex
##   yaw   (Y): + = twist left; - = twist right
##   roll  (Z): + = left hip up (tilt right); - = right hip up (tilt left)
##   arms rest in A-pose on Rigify Freya (~36 deg out), so procedural arm_l adds -0.45 roll
##   and arm_r adds +0.45 roll to bring arms naturally to the sides.
func _compute_biomechanical_targets(
	state: String,
	planar_speed: float,
	vertical_velocity: float,
	turn_rate: float,
	walk_speed: float,
	sprint_speed: float
) -> Dictionary:
	var out: Dictionary = {}
	var arm_adduct_l: float = -0.56 if _skeleton_is_rigify else 0.0
	var arm_adduct_r: float = 0.56 if _skeleton_is_rigify else 0.0
	var turn_bank: float = clampf(-turn_rate * 0.04, -0.14, 0.14)
	var look_turn_yaw: float = clampf(turn_rate * 0.10, -0.32, 0.32)

	# Default relaxed neutral values (never stiff straight arms!)
	var hips_offset := Vector3.ZERO
	var hips_rot := Vector3.ZERO
	var spine_rot := Vector3.ZERO
	var spine1_rot := Vector3.ZERO
	var spine2_rot := Vector3.ZERO
	var neck_rot := Vector3.ZERO
	var neck1_rot := Vector3.ZERO
	var head_rot := Vector3.ZERO

	var shoulder_l_rot := Vector3.ZERO
	var arm_l_rot := Vector3(0.0, 0.0, arm_adduct_l)
	var forearm_l_rot := Vector3(-0.32, 0.0, 0.0)  # ~18 deg relaxed elbow bend
	var hand_l_rot := Vector3(0.0, 0.0, -0.05)

	var shoulder_r_rot := Vector3.ZERO
	var arm_r_rot := Vector3(0.0, 0.0, arm_adduct_r)
	var forearm_r_rot := Vector3(-0.32, 0.0, 0.0)
	var hand_r_rot := Vector3(0.0, 0.0, 0.05)

	var upleg_l_rot := Vector3.ZERO
	var leg_l_rot := Vector3.ZERO
	var foot_l_rot := Vector3.ZERO
	var toe_l_rot := Vector3.ZERO

	var upleg_r_rot := Vector3.ZERO
	var leg_r_rot := Vector3.ZERO
	var foot_r_rot := Vector3.ZERO
	var toe_r_rot := Vector3.ZERO

	var carrier_y_offset: float = 0.0
	var carrier_pitch: float = 0.0
	var carrier_roll: float = 0.0
	var carrier_scale := Vector3.ONE

	match state:
		"idle":
			var breath: float = sin(_idle_time * 1.9)
			var breath_chest: float = sin(_idle_time * 1.9 - 0.35)
			var weight_shift: float = sin(_idle_time * 0.65)
			var micro_look: float = sin(_idle_time * 0.42)

			# Subtle weight transfer onto one hip with spine counter-curve
			hips_offset = Vector3(weight_shift * 0.016, breath * 0.003, 0.0)
			hips_rot = Vector3(0.01 * breath, weight_shift * 0.035, weight_shift * 0.032)
			spine_rot = Vector3(-0.015 + breath_chest * 0.012, -weight_shift * 0.015, -weight_shift * 0.018)
			spine1_rot = Vector3(breath_chest * 0.014, -weight_shift * 0.012, -weight_shift * 0.012)
			spine2_rot = Vector3(breath_chest * 0.018, -weight_shift * 0.010, -weight_shift * 0.008)

			# Vestibular head stabilization & natural ambient glance
			neck_rot = Vector3(-breath_chest * 0.012, micro_look * 0.05 + look_turn_yaw * 0.4, -weight_shift * 0.010)
			head_rot = Vector3(sin(_idle_time * 0.52) * 0.025, micro_look * 0.07 + look_turn_yaw * 0.6, 0.0)

			# Relaxed arms with breathing shoulder rise and slight elbow bend (20-24 deg)
			shoulder_l_rot = Vector3(0.0, 0.0, -0.02 * breath_chest)
			shoulder_r_rot = Vector3(0.0, 0.0, 0.02 * breath_chest)
			arm_l_rot = Vector3(0.04 * breath, 0.0, arm_adduct_l - 0.02 * breath_chest)
			arm_r_rot = Vector3(-0.04 * breath, 0.0, arm_adduct_r + 0.02 * breath_chest)
			forearm_l_rot = Vector3(-0.36 - 0.03 * breath, 0.0, 0.0)
			forearm_r_rot = Vector3(-0.34 + 0.03 * breath, 0.0, 0.0)
			hand_l_rot = Vector3(0.05 * sin(_idle_time * 1.9 - 0.6), 0.0, -0.06)
			hand_r_rot = Vector3(-0.05 * sin(_idle_time * 1.9 - 0.6), 0.0, 0.06)
			carrier_y_offset = ROKOKO_IDLE_GROUND_OFFSET_Y

		"walk":
			# GTA 6 Lucia-style fluid, grounded, weight-transferred walk
			var spd_r: float = clampf(planar_speed / maxf(walk_speed, 0.1), 0.35, 1.35)
			var ph: float = _stride_phase
			var s: float = sin(ph)           # +1 = Left leg forward / Right stance
			var c: float = cos(ph)           # +1 = Left heel strike / transition
			var dbl: float = -cos(ph * 2.0)  # Double-frequency vertical bob (+1 at mid-stance, -1 at double-support)

			# Pelvis: double-frequency vertical bob, lateral weight shift toward stance leg, pelvic list/drop, yaw
			# When s = +1 (Left swinging forward, Right stance): shift right (-X), right hip up (-roll), pelvis twists right (-yaw)
			hips_offset = Vector3(-s * 0.034 * spd_r, dbl * 0.026 * spd_r, 0.0)
			hips_rot = Vector3(
				0.040 * spd_r + 0.018 * dbl,
				-s * 0.145 * spd_r,
				-s * 0.088 * spd_r + turn_bank * 0.35
			)

			# Spine/Chest: expressive counter-twist against pelvis + speed-proportional forward lean
			var lean: float = 0.075 * spd_r
			spine_rot = Vector3(lean * 0.35, s * 0.065 * spd_r, s * 0.034 * spd_r)
			spine1_rot = Vector3(lean * 0.35, s * 0.080 * spd_r, s * 0.034 * spd_r)
			spine2_rot = Vector3(lean * 0.30, s * 0.095 * spd_r, s * 0.028 * spd_r + turn_bank * 0.30)

			# Neck & Head: vestibular stabilization (counteracts torso yaw/roll) + look-into-turn
			neck_rot = Vector3(-lean * 0.40, -s * 0.048 * spd_r + look_turn_yaw * 0.4, -s * 0.024 * spd_r)
			neck1_rot = Vector3(-lean * 0.25, -s * 0.028 * spd_r + look_turn_yaw * 0.3, 0.0)
			head_rot = Vector3(-lean * 0.25 - dbl * 0.018, -s * 0.035 * spd_r + look_turn_yaw * 0.5, -turn_bank * 0.4)

			# Shoulders: clavicle roll/shrug & protraction out-of-phase with pelvis
			shoulder_l_rot = Vector3(0.0, s * 0.11 * spd_r, -0.055 * s * spd_r)
			shoulder_r_rot = Vector3(0.0, s * 0.11 * spd_r, -0.055 * s * spd_r)

			# Arms: fluid GTA 6 out-of-phase shoulder swing with subtle hip clearance
			var arm_l_sw: float = s * 0.50 * spd_r - 0.04
			var arm_r_sw: float = -s * 0.50 * spd_r - 0.04
			arm_l_rot = Vector3(arm_l_sw, -s * 0.085 * spd_r, arm_adduct_l + 0.05 + 0.03 * absf(s))
			arm_r_rot = Vector3(arm_r_sw, -s * 0.085 * spd_r, arm_adduct_r - 0.05 - 0.03 * absf(s))

			# Relaxed elbow bend: 20 deg (-0.35 rad) on backswing -> 38 deg (-0.66 rad) on forward swing
			var elb_l: float = -0.36 - maxf(0.0, -s) * 0.34 * spd_r - maxf(0.0, s) * 0.02
			var elb_r: float = -0.36 - maxf(0.0, s) * 0.34 * spd_r - maxf(0.0, -s) * 0.02
			forearm_l_rot = Vector3(elb_l, 0.0, 0.0)
			forearm_r_rot = Vector3(elb_r, 0.0, 0.0)

			# Delayed wrist/hand follow-through (phase-lagged by ~0.55 rad)
			var s_lag: float = sin(ph - 0.55)
			hand_l_rot = Vector3(s_lag * 0.20 * spd_r, 0.0, -0.08)
			hand_r_rot = Vector3(-s_lag * 0.20 * spd_r, 0.0, 0.08)

			# Legs & Feet: hip flexion/extension, swing knee flexion + heel-strike shock absorption,
			# ankle plantar/dorsiflexion + toe-off curl
			upleg_l_rot = Vector3(-s * 0.52 * spd_r, 0.0, 0.02 * s)
			upleg_r_rot = Vector3(s * 0.52 * spd_r, 0.0, 0.02 * s)

			# Knee flexion: big bend during swing phase, subtle ~12 deg shock absorption on heel strike
			var l_swing_knee: float = maxf(0.0, c) * 0.78 * spd_r
			var l_strike_absorb: float = maxf(0.0, sin(ph - 0.35)) * 0.20 * spd_r
			var r_swing_knee: float = maxf(0.0, -c) * 0.78 * spd_r
			var r_strike_absorb: float = maxf(0.0, -sin(ph - 0.35)) * 0.20 * spd_r
			leg_l_rot = Vector3(0.08 + l_swing_knee + l_strike_absorb, 0.0, 0.0)
			leg_r_rot = Vector3(0.08 + r_swing_knee + r_strike_absorb, 0.0, 0.0)

			# Ankle: dorsiflex (-pitch) before heel strike, plantarflex (+pitch) at push-off
			foot_l_rot = Vector3(-s * 0.26 * spd_r - c * 0.14 * spd_r, 0.0, 0.0)
			foot_r_rot = Vector3(s * 0.26 * spd_r + c * 0.14 * spd_r, 0.0, 0.0)

			# Toe-off curl: toes bend upward (-pitch) during trailing push-off
			toe_l_rot = Vector3(-maxf(0.0, -s) * 0.48 * spd_r, 0.0, 0.0)
			toe_r_rot = Vector3(-maxf(0.0, s) * 0.48 * spd_r, 0.0, 0.0)

		"run":
			# Athletic GTA 6 sprint: 75-95 deg elbow pump, dynamic forward lean, deep knee drive
			var sp_r: float = clampf(planar_speed / maxf(sprint_speed, 0.1), 0.70, 1.30)
			var ph: float = _stride_phase
			var s: float = sin(ph)
			var c: float = cos(ph)
			var dbl: float = -cos(ph * 2.0)

			hips_offset = Vector3(-s * 0.032 * sp_r, dbl * 0.042 * sp_r - 0.025, 0.0)
			hips_rot = Vector3(
				0.10 * sp_r + 0.025 * dbl,
				-s * 0.16 * sp_r,
				-s * 0.075 * sp_r + turn_bank * 0.55
			)

			var lean: float = 0.22 * sp_r
			spine_rot = Vector3(lean * 0.35, s * 0.07 * sp_r, s * 0.03 * sp_r)
			spine1_rot = Vector3(lean * 0.35, s * 0.08 * sp_r, s * 0.03 * sp_r)
			spine2_rot = Vector3(lean * 0.30, s * 0.09 * sp_r, s * 0.02 * sp_r + turn_bank * 0.40)

			neck_rot = Vector3(-lean * 0.45, -s * 0.05 * sp_r + look_turn_yaw * 0.4, -s * 0.02 * sp_r)
			neck1_rot = Vector3(-lean * 0.25, -s * 0.03 * sp_r + look_turn_yaw * 0.3, 0.0)
			head_rot = Vector3(-lean * 0.35 - dbl * 0.02, -s * 0.04 * sp_r + look_turn_yaw * 0.5, -turn_bank * 0.5)

			shoulder_l_rot = Vector3(0.0, s * 0.12 * sp_r, -0.06 * s * sp_r)
			shoulder_r_rot = Vector3(0.0, s * 0.12 * sp_r, -0.06 * s * sp_r)

			arm_l_rot = Vector3(s * 0.78 * sp_r - 0.12, -s * 0.10 * sp_r, arm_adduct_l - 0.08)
			arm_r_rot = Vector3(-s * 0.78 * sp_r - 0.12, -s * 0.10 * sp_r, arm_adduct_r + 0.08)

			# Athletic 75-95 deg elbow bend (-1.31 to -1.66 rad)
			forearm_l_rot = Vector3(-1.42 - maxf(0.0, -s) * 0.22 * sp_r, 0.0, 0.0)
			forearm_r_rot = Vector3(-1.42 - maxf(0.0, s) * 0.22 * sp_r, 0.0, 0.0)

			var s_lag: float = sin(ph - 0.5)
			hand_l_rot = Vector3(s_lag * 0.16 * sp_r, 0.0, -0.08)
			hand_r_rot = Vector3(-s_lag * 0.16 * sp_r, 0.0, 0.08)

			# Deep hip & knee drive
			upleg_l_rot = Vector3(-s * 0.88 * sp_r - 0.10, 0.0, 0.02)
			upleg_r_rot = Vector3(s * 0.88 * sp_r - 0.10, 0.0, -0.02)

			var l_knee: float = maxf(0.0, c) * 1.25 * sp_r + maxf(0.0, sin(ph - 0.3)) * 0.28 * sp_r
			var r_knee: float = maxf(0.0, -c) * 1.25 * sp_r + maxf(0.0, -sin(ph - 0.3)) * 0.28 * sp_r
			leg_l_rot = Vector3(0.14 + l_knee, 0.0, 0.0)
			leg_r_rot = Vector3(0.14 + r_knee, 0.0, 0.0)

			foot_l_rot = Vector3(-s * 0.36 * sp_r - c * 0.18 * sp_r, 0.0, 0.0)
			foot_r_rot = Vector3(s * 0.36 * sp_r + c * 0.18 * sp_r, 0.0, 0.0)
			toe_l_rot = Vector3(-maxf(0.0, -s) * 0.62 * sp_r, 0.0, 0.0)
			toe_r_rot = Vector3(-maxf(0.0, s) * 0.62 * sp_r, 0.0, 0.0)

		"slide":
			hips_offset = Vector3(0.0, -0.36, 0.0)
			hips_rot = Vector3(-0.55, 0.18, 0.14 + turn_bank * 0.4)
			spine_rot = Vector3(-0.12, -0.10, -0.06)
			spine1_rot = Vector3(-0.10, -0.08, -0.04)
			spine2_rot = Vector3(-0.08, -0.06, -0.04)
			neck_rot = Vector3(0.32, 0.04, 0.0)
			head_rot = Vector3(0.34, -0.08 + look_turn_yaw * 0.5, -0.06)
			shoulder_l_rot = Vector3(0.0, 0.08, -0.10)
			shoulder_r_rot = Vector3(0.0, -0.08, 0.10)
			arm_l_rot = Vector3(-0.45, 0.15, arm_adduct_l - 0.35)
			arm_r_rot = Vector3(0.55, -0.15, arm_adduct_r + 0.40)
			forearm_l_rot = Vector3(-0.75, 0.0, 0.0)
			forearm_r_rot = Vector3(-0.55, 0.0, 0.0)
			# Lead leg extended forward, trailing leg tucked
			upleg_l_rot = Vector3(-1.05, 0.0, 0.06)
			leg_l_rot = Vector3(0.28, 0.0, 0.0)
			foot_l_rot = Vector3(-0.22, 0.0, 0.0)
			upleg_r_rot = Vector3(0.35, 0.0, -0.12)
			leg_r_rot = Vector3(1.15, 0.0, 0.0)
			foot_r_rot = Vector3(0.35, 0.0, 0.0)
			carrier_y_offset = -0.10

		"crouch":
			var breath: float = sin(_idle_time * 1.9)
			hips_offset = Vector3(0.0, -0.26 + breath * 0.005, 0.0)
			hips_rot = Vector3(0.18, 0.04, 0.0)
			spine_rot = Vector3(0.10 + breath * 0.01, -0.02, 0.0)
			spine1_rot = Vector3(0.10 + breath * 0.01, -0.02, 0.0)
			spine2_rot = Vector3(0.08 + breath * 0.012, 0.0, 0.0)
			neck_rot = Vector3(-0.22, look_turn_yaw * 0.4, 0.0)
			head_rot = Vector3(-0.22, look_turn_yaw * 0.6, 0.0)
			arm_l_rot = Vector3(-0.32, 0.08, arm_adduct_l - 0.10)
			arm_r_rot = Vector3(-0.26, -0.08, arm_adduct_r + 0.10)
			forearm_l_rot = Vector3(-0.85, 0.0, 0.0)
			forearm_r_rot = Vector3(-0.80, 0.0, 0.0)
			upleg_l_rot = Vector3(-0.78, 0.08, 0.06)
			leg_l_rot = Vector3(1.18, 0.0, 0.0)
			foot_l_rot = Vector3(-0.48, 0.0, 0.0)
			upleg_r_rot = Vector3(-0.55, -0.08, -0.06)
			leg_r_rot = Vector3(1.05, 0.0, 0.0)
			foot_r_rot = Vector3(-0.42, 0.0, 0.0)

		"crouch_walk":
			var cr_r: float = clampf(planar_speed / maxf(walk_speed, 0.1), 0.25, 0.90)
			var ph: float = _stride_phase
			var s: float = sin(ph)
			var c: float = cos(ph)
			var dbl: float = -cos(ph * 2.0)

			hips_offset = Vector3(-s * 0.024 * cr_r, -0.27 + dbl * 0.016 * cr_r, 0.0)
			hips_rot = Vector3(0.20, -s * 0.10 * cr_r, -s * 0.05 * cr_r + turn_bank * 0.3)
			spine_rot = Vector3(0.11, s * 0.04 * cr_r, s * 0.02 * cr_r)
			spine1_rot = Vector3(0.11, s * 0.05 * cr_r, s * 0.02 * cr_r)
			spine2_rot = Vector3(0.09, s * 0.05 * cr_r, s * 0.02 * cr_r)
			neck_rot = Vector3(-0.24, -s * 0.03 * cr_r + look_turn_yaw * 0.4, 0.0)
			head_rot = Vector3(-0.24, -s * 0.03 * cr_r + look_turn_yaw * 0.5, 0.0)

			arm_l_rot = Vector3(s * 0.32 * cr_r - 0.28, 0.06, arm_adduct_l - 0.12)
			arm_r_rot = Vector3(-s * 0.32 * cr_r - 0.28, -0.06, arm_adduct_r + 0.12)
			forearm_l_rot = Vector3(-0.92, 0.0, 0.0)
			forearm_r_rot = Vector3(-0.92, 0.0, 0.0)

			upleg_l_rot = Vector3(-0.68 - s * 0.45 * cr_r, 0.06, 0.05)
			upleg_r_rot = Vector3(-0.68 + s * 0.45 * cr_r, -0.06, -0.05)
			leg_l_rot = Vector3(1.12 + maxf(0.0, c) * 0.35 * cr_r, 0.0, 0.0)
			leg_r_rot = Vector3(1.12 + maxf(0.0, -c) * 0.35 * cr_r, 0.0, 0.0)
			foot_l_rot = Vector3(-0.45 - s * 0.18 * cr_r, 0.0, 0.0)
			foot_r_rot = Vector3(-0.45 + s * 0.18 * cr_r, 0.0, 0.0)
			toe_l_rot = Vector3(-maxf(0.0, -s) * 0.40 * cr_r, 0.0, 0.0)
			toe_r_rot = Vector3(-maxf(0.0, s) * 0.40 * cr_r, 0.0, 0.0)

		"jump_takeoff":
			hips_offset = Vector3(0.0, -0.14, 0.0)
			hips_rot = Vector3(0.14, 0.0, 0.0)
			spine_rot = Vector3(0.10, 0.0, 0.0)
			spine1_rot = Vector3(0.08, 0.0, 0.0)
			spine2_rot = Vector3(0.06, 0.0, 0.0)
			neck_rot = Vector3(-0.14, 0.0, 0.0)
			head_rot = Vector3(-0.12, 0.0, 0.0)
			arm_l_rot = Vector3(0.35, 0.0, arm_adduct_l - 0.14)
			arm_r_rot = Vector3(0.35, 0.0, arm_adduct_r + 0.14)
			forearm_l_rot = Vector3(-0.85, 0.0, 0.0)
			forearm_r_rot = Vector3(-0.85, 0.0, 0.0)
			upleg_l_rot = Vector3(-0.52, 0.0, 0.04)
			upleg_r_rot = Vector3(-0.38, 0.0, -0.04)
			leg_l_rot = Vector3(0.85, 0.0, 0.0)
			leg_r_rot = Vector3(0.72, 0.0, 0.0)
			foot_l_rot = Vector3(-0.32, 0.0, 0.0)
			foot_r_rot = Vector3(-0.26, 0.0, 0.0)

		"air":
			var ascent: float = clampf(vertical_velocity / 6.0, -1.0, 1.0)
			var t: float = (ascent + 1.0) * 0.5  # 0 = falling, 1 = rising
			hips_offset = Vector3(0.0, lerpf(-0.04, 0.04, t), 0.0)
			hips_rot = Vector3(lerpf(0.16, -0.06, t), 0.05, 0.0)
			spine_rot = Vector3(lerpf(0.10, -0.04, t), -0.03, 0.0)
			spine1_rot = Vector3(lerpf(0.08, -0.04, t), -0.02, 0.0)
			spine2_rot = Vector3(lerpf(0.06, -0.02, t), 0.0, 0.0)
			neck_rot = Vector3(lerpf(-0.14, 0.06, t), 0.0, 0.0)
			head_rot = Vector3(lerpf(-0.14, 0.06, t), look_turn_yaw * 0.5, 0.0)
			arm_l_rot = Vector3(lerpf(-0.65, -1.10, t), 0.0, arm_adduct_l - 0.32)
			arm_r_rot = Vector3(lerpf(-0.50, -0.90, t), 0.0, arm_adduct_r + 0.32)
			forearm_l_rot = Vector3(-0.95, 0.0, 0.0)
			forearm_r_rot = Vector3(-0.88, 0.0, 0.0)
			upleg_l_rot = Vector3(lerpf(-0.42, -0.78, t), 0.0, 0.05)
			upleg_r_rot = Vector3(lerpf(0.18, 0.05, t), 0.0, -0.05)
			leg_l_rot = Vector3(lerpf(0.75, 1.15, t), 0.0, 0.0)
			leg_r_rot = Vector3(lerpf(0.35, 0.65, t), 0.0, 0.0)
			foot_l_rot = Vector3(0.28, 0.0, 0.0)
			foot_r_rot = Vector3(0.35, 0.0, 0.0)

		"land":
			var k: float = _land_impact_strength
			hips_offset = Vector3(0.0, -0.18 * k, 0.0)
			hips_rot = Vector3(0.16 * k, 0.0, 0.0)
			spine_rot = Vector3(0.10 * k, 0.0, 0.0)
			spine1_rot = Vector3(0.10 * k, 0.0, 0.0)
			spine2_rot = Vector3(0.08 * k, 0.0, 0.0)
			neck_rot = Vector3(-0.16 * k, 0.0, 0.0)
			head_rot = Vector3(-0.14 * k, 0.0, 0.0)
			arm_l_rot = Vector3(0.22 * k, 0.0, arm_adduct_l - 0.22 * k)
			arm_r_rot = Vector3(0.22 * k, 0.0, arm_adduct_r + 0.22 * k)
			forearm_l_rot = Vector3(-0.65 * k - 0.28, 0.0, 0.0)
			forearm_r_rot = Vector3(-0.65 * k - 0.28, 0.0, 0.0)
			upleg_l_rot = Vector3(-0.62 * k, 0.0, 0.06)
			upleg_r_rot = Vector3(-0.48 * k, 0.0, -0.06)
			leg_l_rot = Vector3(0.95 * k, 0.0, 0.0)
			leg_r_rot = Vector3(0.82 * k, 0.0, 0.0)
			foot_l_rot = Vector3(-0.35 * k, 0.0, 0.0)
			foot_r_rot = Vector3(-0.30 * k, 0.0, 0.0)

		"land_roll":
			var arc: float = sin(_roll_progress * PI)
			hips_offset = Vector3(0.0, -0.22 * arc, 0.0)
			spine_rot = Vector3(0.22 * arc, 0.0, 0.0)
			spine1_rot = Vector3(0.22 * arc, 0.0, 0.0)
			spine2_rot = Vector3(0.20 * arc, 0.0, 0.0)
			neck_rot = Vector3(0.25 * arc, 0.0, 0.0)
			head_rot = Vector3(0.25 * arc, 0.0, 0.0)
			arm_l_rot = Vector3(-0.95 * arc, 0.0, arm_adduct_l - 0.15 * arc)
			arm_r_rot = Vector3(-0.95 * arc, 0.0, arm_adduct_r + 0.15 * arc)
			forearm_l_rot = Vector3(-1.35 * arc - 0.30, 0.0, 0.0)
			forearm_r_rot = Vector3(-1.35 * arc - 0.30, 0.0, 0.0)
			upleg_l_rot = Vector3(-1.15 * arc, 0.0, 0.0)
			upleg_r_rot = Vector3(-1.05 * arc, 0.0, 0.0)
			leg_l_rot = Vector3(1.55 * arc, 0.0, 0.0)
			leg_r_rot = Vector3(1.45 * arc, 0.0, 0.0)
			carrier_pitch = _roll_progress * TAU
			carrier_roll = arc * 0.18
			carrier_y_offset = -0.32 * arc

		"strafe":
			var step: float = sin(_stride_phase)
			var dbl: float = -cos(_stride_phase * 2.0)
			hips_offset = Vector3(-_strafe_dir * 0.03, dbl * 0.02 - 0.02, 0.0)
			hips_rot = Vector3(0.06, -_strafe_dir * 0.24, -_strafe_dir * 0.08)
			spine_rot = Vector3(0.05, _strafe_dir * 0.08, _strafe_dir * 0.03)
			spine1_rot = Vector3(0.05, _strafe_dir * 0.08, _strafe_dir * 0.02)
			spine2_rot = Vector3(0.04, _strafe_dir * 0.08, 0.0)
			neck_rot = Vector3(-0.06, _strafe_dir * 0.04, 0.0)
			head_rot = Vector3(-0.06, _strafe_dir * 0.06, 0.0)
			arm_l_rot = Vector3(-0.32 - step * 0.18, 0.0, arm_adduct_l - 0.15)
			arm_r_rot = Vector3(-0.32 + step * 0.18, 0.0, arm_adduct_r + 0.15)
			forearm_l_rot = Vector3(-0.85, 0.0, 0.0)
			forearm_r_rot = Vector3(-0.85, 0.0, 0.0)
			upleg_l_rot = Vector3(-0.18 + step * 0.22, 0.0, maxf(0.0, step * _strafe_dir) * 0.34)
			upleg_r_rot = Vector3(-0.18 - step * 0.22, 0.0, -maxf(0.0, -step * _strafe_dir) * 0.34)
			leg_l_rot = Vector3(0.30 + maxf(0.0, step) * 0.35, 0.0, 0.0)
			leg_r_rot = Vector3(0.30 + maxf(0.0, -step) * 0.35, 0.0, 0.0)

		"turn_left", "turn_right":
			var dir_sign: float = 1.0 if state == "turn_left" else -1.0
			var step: float = sin(_stride_phase)
			hips_offset = Vector3(0.0, absf(step) * 0.015 - 0.01, 0.0)
			hips_rot = Vector3(0.02, dir_sign * 0.16 * step, -dir_sign * 0.04)
			spine_rot = Vector3(0.02, dir_sign * 0.08, 0.0)
			spine1_rot = Vector3(0.02, dir_sign * 0.08, 0.0)
			spine2_rot = Vector3(0.02, dir_sign * 0.10, 0.0)
			neck_rot = Vector3(0.0, dir_sign * 0.14, 0.0)
			head_rot = Vector3(0.0, dir_sign * 0.18, 0.0)
			arm_l_rot = Vector3(step * 0.18, 0.0, arm_adduct_l)
			arm_r_rot = Vector3(-step * 0.18, 0.0, arm_adduct_r)
			forearm_l_rot = Vector3(-0.42, 0.0, 0.0)
			forearm_r_rot = Vector3(-0.42, 0.0, 0.0)
			upleg_l_rot = Vector3(-step * 0.20, 0.0, 0.0)
			upleg_r_rot = Vector3(step * 0.20, 0.0, 0.0)
			leg_l_rot = Vector3(0.15 + maxf(0.0, step) * 0.35, 0.0, 0.0)
			leg_r_rot = Vector3(0.15 + maxf(0.0, -step) * 0.35, 0.0, 0.0)

		"interact":
			var reach: float = sin(_interact_progress * PI)
			hips_offset = Vector3(0.0, -0.04 * reach, 0.0)
			hips_rot = Vector3(0.06 * reach, -0.08 * reach, 0.0)
			spine_rot = Vector3(0.06 * reach, -0.06 * reach, 0.0)
			spine1_rot = Vector3(0.06 * reach, -0.06 * reach, 0.0)
			spine2_rot = Vector3(0.06 * reach, -0.08 * reach, 0.0)
			neck_rot = Vector3(0.04 * reach, 0.05 * reach, 0.0)
			head_rot = Vector3(0.06 * reach, 0.06 * reach, 0.0)
			arm_r_rot = Vector3(-1.10 * reach, 0.0, arm_adduct_r + 0.08)
			forearm_r_rot = Vector3(-0.45 - 0.35 * reach, 0.0, 0.0)
			arm_l_rot = Vector3(-0.18 * reach, 0.0, arm_adduct_l)
			forearm_l_rot = Vector3(-0.40, 0.0, 0.0)

		"driving":
			hips_offset = Vector3(0.0, -0.34, 0.0)
			hips_rot = Vector3(-0.16, 0.0, -_driving_steer * 0.05)
			spine_rot = Vector3(-0.06, _driving_steer * 0.04, 0.0)
			spine1_rot = Vector3(-0.06, _driving_steer * 0.04, 0.0)
			spine2_rot = Vector3(-0.04, _driving_steer * 0.05, 0.0)
			neck_rot = Vector3(0.08, _driving_steer * 0.08, 0.0)
			head_rot = Vector3(0.06, _driving_steer * 0.14, 0.0)
			arm_l_rot = Vector3(-0.98 + _driving_steer * 0.22, 0.12, arm_adduct_l)
			arm_r_rot = Vector3(-0.98 - _driving_steer * 0.22, -0.12, arm_adduct_r)
			forearm_l_rot = Vector3(-0.62, 0.0, 0.0)
			forearm_r_rot = Vector3(-0.62, 0.0, 0.0)
			upleg_l_rot = Vector3(-1.28, 0.0, 0.06)
			upleg_r_rot = Vector3(-1.22, 0.0, -0.06)
			leg_l_rot = Vector3(1.22, 0.0, 0.0)
			leg_r_rot = Vector3(1.16, 0.0, 0.0)
			carrier_y_offset = -0.14
			carrier_scale = Vector3(0.96, 0.90, 0.96)

	out["hips_offset"] = hips_offset
	out["hips_rot"] = hips_rot
	out["spine_rot"] = spine_rot
	out["spine1_rot"] = spine1_rot
	out["spine2_rot"] = spine2_rot
	out["neck_rot"] = neck_rot
	out["neck1_rot"] = neck1_rot
	out["head_rot"] = head_rot
	out["shoulder_l_rot"] = shoulder_l_rot
	out["arm_l_rot"] = arm_l_rot
	out["forearm_l_rot"] = forearm_l_rot
	out["hand_l_rot"] = hand_l_rot
	out["shoulder_r_rot"] = shoulder_r_rot
	out["arm_r_rot"] = arm_r_rot
	out["forearm_r_rot"] = forearm_r_rot
	out["hand_r_rot"] = hand_r_rot
	out["upleg_l_rot"] = upleg_l_rot
	out["leg_l_rot"] = leg_l_rot
	out["foot_l_rot"] = foot_l_rot
	out["toe_l_rot"] = toe_l_rot
	out["upleg_r_rot"] = upleg_r_rot
	out["leg_r_rot"] = leg_r_rot
	out["foot_r_rot"] = foot_r_rot
	out["toe_r_rot"] = toe_r_rot
	out["carrier_y_offset"] = carrier_y_offset
	out["carrier_pitch"] = carrier_pitch
	out["carrier_roll"] = carrier_roll
	out["carrier_scale"] = carrier_scale
	return out


func _cache_humanoid_bones(skeleton: Skeleton3D) -> void:
	_bone_map.clear()
	_bone_rest_q.clear()
	_bone_global_rest_q.clear()
	_bone_rest_pos.clear()
	_bone_pose_cache.clear()
	_skeleton_is_rigify = false

	if not is_instance_valid(skeleton):
		return

	for key: String in BONE_CANDIDATES.keys():
		var candidates: Array = BONE_CANDIDATES[key]
		for cand: Variant in candidates:
			var bname: String = String(cand)
			var idx: int = skeleton.find_bone(bname)
			if idx >= 0:
				_bone_map[key] = idx
				if bname.begins_with("DEF-"):
					_skeleton_is_rigify = true
				var rest_xf: Transform3D = skeleton.get_bone_rest(idx)
				var grest_xf: Transform3D = skeleton.get_bone_global_rest(idx)
				var rest_q: Quaternion = rest_xf.basis.get_rotation_quaternion().normalized()
				_bone_rest_q[idx] = rest_q
				_bone_global_rest_q[idx] = grest_xf.basis.get_rotation_quaternion().normalized()
				_bone_rest_pos[idx] = rest_xf.origin
				_bone_pose_cache[idx] = rest_q
				break

	var hips_idx: int = _bone_map.get("hips", -1)
	if hips_idx >= 0:
		_hips_pos_cache = _bone_rest_pos.get(hips_idx, Vector3.ZERO)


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
	var pelvis_x: float = 0.0
	var pelvis_pitch: float = 0.0
	var pelvis_yaw: float = 0.0
	var pelvis_roll: float = 0.0
	var torso_pitch: float = 0.0
	var torso_yaw: float = 0.0
	var torso_roll: float = 0.0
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
			pelvis_x = weight_shift * 0.015
			pelvis_y = _pelvis_base_y + breath * 0.009
			pelvis_roll = weight_shift * 0.024
			pelvis_yaw = weight_shift * 0.03
			torso_pitch = breath * 0.020
			torso_yaw = -weight_shift * 0.025
			torso_roll = -weight_shift * 0.015
			head_yaw = sin(_idle_time * 0.62) * 0.075
			head_pitch = -breath * 0.015 + sin(_idle_time * 0.42) * 0.02
			arm_l_pitch = sin(_idle_time * 1.4) * 0.035 - 0.08
			arm_r_pitch = -sin(_idle_time * 1.4) * 0.035 - 0.08
			arm_l_roll = 0.055 + breath * 0.012
			arm_r_roll = -0.055 - breath * 0.012

		"walk":
			var speed_ratio: float = clampf(planar_speed / maxf(walk_speed, 0.1), 0.25, 1.3)
			var swing: float = sin(_stride_phase)
			var bob: float = -cos(_stride_phase * 2.0)
			pelvis_x = -swing * 0.022 * speed_ratio
			pelvis_y = _pelvis_base_y + bob * 0.022 * speed_ratio
			pelvis_roll = -swing * 0.045 * speed_ratio + clampf(-turn_rate * 0.03, -0.07, 0.07)
			pelvis_yaw = -swing * 0.08 * speed_ratio
			torso_pitch = 0.07 * speed_ratio
			torso_yaw = swing * 0.10 * speed_ratio
			torso_roll = swing * 0.025 * speed_ratio
			head_pitch = -0.04 * speed_ratio
			head_yaw = clampf(turn_rate * 0.08, -0.25, 0.25) - swing * 0.02
			leg_l_pitch = swing * 0.56 * speed_ratio
			leg_r_pitch = -swing * 0.56 * speed_ratio
			arm_l_pitch = -swing * 0.44 * speed_ratio - 0.08
			arm_r_pitch = swing * 0.44 * speed_ratio - 0.08
			arm_l_roll = 0.06
			arm_r_roll = -0.06

		"run":
			var sprint_ratio: float = clampf(planar_speed / maxf(sprint_speed, 0.1), 0.7, 1.25)
			var swing: float = sin(_stride_phase)
			var bounce: float = -cos(_stride_phase * 2.0)
			pelvis_x = -swing * 0.028 * sprint_ratio
			pelvis_y = _pelvis_base_y + bounce * 0.045 * sprint_ratio - 0.025
			pelvis_pitch = 0.09 * sprint_ratio
			pelvis_roll = -swing * 0.06 * sprint_ratio + clampf(-turn_rate * 0.055, -0.14, 0.14)
			pelvis_yaw = -swing * 0.14 * sprint_ratio
			torso_pitch = 0.24 * sprint_ratio
			torso_yaw = swing * 0.18 * sprint_ratio
			torso_roll = swing * 0.03 * sprint_ratio
			head_pitch = -0.18 * sprint_ratio
			leg_l_pitch = swing * 0.96 * sprint_ratio
			leg_r_pitch = -swing * 0.96 * sprint_ratio
			arm_l_pitch = -swing * 0.92 * sprint_ratio - 0.24
			arm_r_pitch = swing * 0.92 * sprint_ratio - 0.24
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
		_pelvis_pivot.position.x = lerpf(_pelvis_pivot.position.x, pelvis_x, blend)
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
		_torso_pivot.rotation.z = lerpf(_torso_pivot.rotation.z, torso_roll, blend)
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
	_clip_bridge.advance(0.0)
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
			_clip_bridge.advance(0.0)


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
	_bone_map.clear()
	_bone_rest_q.clear()
	_bone_global_rest_q.clear()
	_bone_rest_pos.clear()
	_bone_pose_cache.clear()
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
