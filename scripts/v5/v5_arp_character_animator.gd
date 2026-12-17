class_name V5ARPCharacterAnimator
extends Node
## =============================================================================
## No Way Home (V5) — Biomechanical Zero-Gliding Character Animator
## -----------------------------------------------------------------------------
## Drives ARP skeletons (protagonist_streetwear.glb, aria_blake.glb,
## jacket_man.glb), Rigify, Mixamo, and generic humanoid skeletons — plus
## graceful static-mesh fallback for unrigged crowd NPCs:
##   1. True Stride-Locked Gait Phase (Zero Gliding / Zero Foot Skate):
##      Drives gait_phase strictly from actual horizontal distance traveled:
##        gait_phase += (speed * delta * TAU) / stride_length
##      where WALK_STRIDE_LENGTH = 1.38 m and JOG_STRIDE_LENGTH = 2.15 m.
##   2. Case-Insensitive Multi-Rig Bone Auto-Detection:
##      Resolves ARP (thigh_stretch.l/r, leg_stretch.l/r, foot.l/r,
##      arm_stretch.l/r, forearm_stretch.l/r, spine_01..03.x, head.x,
##      root.x/root_ref.x/pelvis + numeric glTF/FBX suffixes), Rigify
##      (DEF-thigh.L, DEF-shin.L, DEF-upper_arm.L, ...), Mixamo
##      (mixamorig:LeftUpLeg, ...), and generic humanoids (UpperLeg_L, ...).
##   3. Natural Human Walk & Organic Idle Biomechanics:
##      - Pelvis: 2x vertical bounce (+0.028m mid-stance, -0.015m heel strike),
##        pelvic yaw twist (±7 deg), subtle swing-side hip drop (±3.5 deg).
##      - Legs: +28 deg forward swing / -20 deg push-off, asymmetric knee
##        flexion (6 deg stance -> 52 deg swing clearance), ankle ±14 deg.
##      - Upper Body & Arms: counter-rotating chest/spine (±8 deg opposite
##        pelvis), relaxed natural arm drop (14 deg elbow bend at rest, never
##        T-pose), opposite-phase arm swing (±22 deg shoulder, 12-32 deg
##        dynamic elbow flex), head stabilization + organic slow look-around.
##      - Idle: per-character seeded asymmetric contrapposto weight shift,
##        0.28 Hz slow chest breathing, 16 deg relaxed elbow bend, and
##        unique head micro-glances so no two NPCs ever sway in sync.
##   4. Grounded Contact Shadow:
##      Automatically attaches a soft radial-alpha dark contact shadow quad
##      at Y = 0.015m beneath the character's feet (unshaded, alpha, no shadow
##      casting) so every character feels physically anchored to the floor.
## =============================================================================

signal state_changed(new_state: String)
signal punch_triggered(punch_clip: String)

# True stride-locked gait cycle lengths (meters per full 2-step cycle)
const WALK_STRIDE_LENGTH := 1.38
const JOG_STRIDE_LENGTH := 2.15
const RUN_STRIDE_LENGTH := 2.85
const CROUCH_STRIDE_LENGTH := 1.05
const STRAFE_STRIDE_LENGTH := 1.15

const WALK_REF_SPEED := 1.85
const JOG_REF_SPEED := 3.85
const RUN_REF_SPEED := 6.20
const SPEED_SMOOTH_TAU := 0.075
const GROUND_POSE_TAU := 0.062
const JUMP_POSE_TAU := 0.045
const PUNCH_POSE_TAU := 0.024

# Biomechanical walk constants (radians)
const WALK_PELVIS_BOUNCE_HIGH := 0.028       # +0.028 m mid-stance
const WALK_PELVIS_BOUNCE_LOW := -0.015       # -0.015 m heel strike
const WALK_PELVIS_YAW_RAD := 0.12217305      # ±7.0 deg
const WALK_PELVIS_DROP_RAD := 0.06108652     # ±3.5 deg swing-side hip drop
const WALK_CHEST_COUNTER_YAW_RAD := 0.139626 # ±8.0 deg opposite pelvis
const WALK_HIP_FLEX_FWD_RAD := 0.48869219    # +28.0 deg forward swing
const WALK_HIP_EXT_BACK_RAD := 0.34906585    # -20.0 deg push-off
const WALK_KNEE_STANCE_RAD := 0.10471976     # 6.0 deg nearly straight stance
const WALK_KNEE_SWING_RAD := 0.90757121      # 52.0 deg swing clearance
const WALK_ANKLE_AMP_RAD := 0.24434610       # ±14.0 deg plantar/dorsiflexion
const WALK_ARM_SWING_RAD := 0.38397244       # ±22.0 deg opposite-phase swing
const WALK_ELBOW_MIN_RAD := 0.20943951       # 12.0 deg backswing elbow flex
const WALK_ELBOW_REST_RAD := 0.20943951      # 12.0 deg natural arm rest bend
const WALK_ELBOW_MAX_RAD := 0.55850536       # 32.0 deg forward-swing elbow flex
const IDLE_ARM_FWD_PITCH_RAD := 0.08726646   # 5.0 deg subtle forward arm pitch (4-6 deg)
const IDLE_ELBOW_BEND_RAD := 0.20943951      # 12.0 deg relaxed idle elbow bend (10-14 deg)
const IDLE_FOREARM_PRONATION_RAD := 0.314159 # 18.0 deg natural pronation (palms face thighs)
const IDLE_FINGER_CURL := 0.46               # Natural relaxed curl (18-32 deg per phalanx)
const IDLE_STANCE_KNEE_RAD := 0.06108652     # 3.5 deg soft standing stance knee
const IDLE_RELAX_KNEE_DELTA_RAD := 0.064577  # +3.7 deg softer non-weight-bearing knee (3-4 deg)
const IDLE_BREATH_HZ := 0.25                 # 0.25 Hz calm natural chest breathing

const CONTACT_SHADOW_NAME := "GroundedContactShadow"
const CONTACT_SHADOW_Y := 0.015
const CONTACT_SHADOW_SIZE := 0.88

const MAX_TURN_BANK_RAD := 0.10472           # ±6 deg
const MAX_HEAD_LOOK_RAD := 0.26180           # ±15 deg

const PUNCH_BLEND_IN := 0.08
const PUNCH_BLEND_OUT := 0.16
const PUNCH_COMBO_WINDOW := 0.65
const PUNCH_CHAIN_THRESHOLD := 0.60

## Multi-rig canonical humanoid bone candidates (case-insensitive; supports ARP,
## Sketchfab/FBX numeric suffixes, Rigify DEF-*, Mixamo mixamorig:*, and generic).
const ARP_BONE_MAP: Dictionary = {
	"hips": [
		"root.x", "root_ref.x", "pelvis", "hips",
		"def-spine", "def-pelvis", "mixamorig:hips", "hip", "root",
	],
	"spine": [
		"spine_01.x", "spine", "def-spine.001", "mixamorig:spine",
		"spine_01", "spine1", "abdomen",
	],
	"spine1": [
		"spine_02.x", "spine1", "def-spine.002", "mixamorig:spine1",
		"spine_02", "chest",
	],
	"spine2": [
		"spine_03.x", "spine2", "def-spine.003", "mixamorig:spine2",
		"spine_03", "upperchest", "upper_chest", "chest",
	],
	"neck": [
		"neck.x", "neck", "def-spine.004", "def-neck",
		"mixamorig:neck", "neck_01",
	],
	"head": [
		"head.x", "head", "def-spine.006", "def-head",
		"mixamorig:head",
	],
	"shoulder_l": [
		"shoulder.l", "def-shoulder.l", "mixamorig:leftshoulder",
		"leftshoulder", "clavicle_l", "shoulder_l", "l_clavicle", "clavicle.l",
	],
	"shoulder_r": [
		"shoulder.r", "def-shoulder.r", "mixamorig:rightshoulder",
		"rightshoulder", "clavicle_r", "shoulder_r", "r_clavicle", "clavicle.r",
	],
	"arm_twist_offset_l": ["c_arm_twist_offset.l"],
	"arm_twist_offset_r": ["c_arm_twist_offset.r"],
	"arm_stretch_l": [
		"arm_stretch.l", "def-upper_arm.l", "mixamorig:leftarm",
		"leftarm", "leftupperarm", "upperarm_l", "upper_arm.l",
		"upperarm.l", "arm.l", "arm_l", "l_upperarm",
	],
	"arm_stretch_r": [
		"arm_stretch.r", "def-upper_arm.r", "mixamorig:rightarm",
		"rightarm", "rightupperarm", "upperarm_r", "upper_arm.r",
		"upperarm.r", "arm.r", "arm_r", "r_upperarm",
	],
	"arm_twist_l": ["arm_twist.l", "def-upper_arm.l.001", "upperarm_twist_01_l"],
	"arm_twist_r": ["arm_twist.r", "def-upper_arm.r.001", "upperarm_twist_01_r"],
	"forearm_l": [
		"forearm_stretch.l", "def-forearm.l", "mixamorig:leftforearm",
		"leftforearm", "leftlowerarm", "lowerarm_l", "forearm_l",
		"forearm.l", "l_forearm", "lower_arm.l",
	],
	"forearm_r": [
		"forearm_stretch.r", "def-forearm.r", "mixamorig:rightforearm",
		"rightforearm", "rightlowerarm", "lowerarm_r", "forearm_r",
		"forearm.r", "r_forearm", "lower_arm.r",
	],
	"forearm_twist_l": ["forearm_twist.l", "def-forearm.l.001", "lowerarm_twist_01_l"],
	"forearm_twist_r": ["forearm_twist.r", "def-forearm.r.001", "lowerarm_twist_01_r"],
	"hand_l": [
		"hand.l", "def-hand.l", "mixamorig:lefthand",
		"lefthand", "hand_l", "l_hand",
	],
	"hand_r": [
		"hand.r", "def-hand.r", "mixamorig:righthand",
		"righthand", "hand_r", "r_hand",
	],
	"thigh_stretch_l": [
		"thigh_stretch.l", "def-thigh.l", "mixamorig:leftupleg",
		"leftupleg", "leftupperleg", "upperleg_l", "upper_leg.l",
		"thigh_l", "thigh.l", "l_thigh",
	],
	"thigh_stretch_r": [
		"thigh_stretch.r", "def-thigh.r", "mixamorig:rightupleg",
		"rightupleg", "rightupperleg", "upperleg_r", "upper_leg.r",
		"thigh_r", "thigh.r", "r_thigh",
	],
	"thigh_twist_l": ["thigh_twist.l", "def-thigh.l.001", "thigh_twist_01_l"],
	"thigh_twist_r": ["thigh_twist.r", "def-thigh.r.001", "thigh_twist_01_r"],
	"leg_l": [
		"leg_stretch.l", "def-shin.l", "mixamorig:leftleg",
		"leftleg", "leftlowerleg", "lowerleg_l", "lower_leg.l",
		"shin_l", "shin.l", "calf_l", "leg_l", "leg.l", "l_calf",
	],
	"leg_r": [
		"leg_stretch.r", "def-shin.r", "mixamorig:rightleg",
		"rightleg", "rightlowerleg", "lowerleg_r", "lower_leg.r",
		"shin_r", "shin.r", "calf_r", "leg_r", "leg.r", "r_calf",
	],
	"leg_twist_l": ["leg_twist.l", "def-shin.l.001", "calf_twist_01_l"],
	"leg_twist_r": ["leg_twist.r", "def-shin.r.001", "calf_twist_01_r"],
	"foot_l": [
		"foot.l", "def-foot.l", "mixamorig:leftfoot",
		"leftfoot", "foot_l", "l_foot",
	],
	"foot_r": [
		"foot.r", "def-foot.r", "mixamorig:rightfoot",
		"rightfoot", "foot_r", "r_foot",
	],
	"toe_l": [
		"toes_01.l", "def-toe.l", "mixamorig:lefttoebase",
		"lefttoebase", "lefttoe", "toe_l", "toes_l", "toe.l", "ball_l", "l_toe",
	],
	"toe_r": [
		"toes_01.r", "def-toe.r", "mixamorig:righttoebase",
		"righttoebase", "righttoe", "toe_r", "toes_r", "toe.r", "ball_r", "r_toe",
	],
}

## Optional auto-tick mode (useful when attached directly to Hero NPCs like Aria Blake / Jacket Man).
@export var auto_process: bool = false
@export var default_state: String = "idle"
@export var talking_energy: float = 1.0
@export var enable_contact_shadow: bool = true

var _skeleton: Skeleton3D = null
var _model_root: Node3D = null
var _static_mesh_target: Node3D = null
var _static_mesh_base_pos: Vector3 = Vector3.ZERO
var _static_mesh_base_rot: Vector3 = Vector3.ZERO
var _contact_shadow: MeshInstance3D = null
var _is_bound: bool = false
var _rig_type: String = "unbound"

# Transform between Skeleton3D local space and character-root space (+Y up, +Z forward, meters)
var _skel_to_char: Transform3D = Transform3D.IDENTITY
var _char_to_skel: Transform3D = Transform3D.IDENTITY

# Resolved canonical bone indices
var _bones: Dictionary = {}              # key -> int bone_idx
var _finger_bones_l: Array[int] = []
var _finger_bones_r: Array[int] = []
var _finger_rest_q: Dictionary = {}      # bone_idx -> local rest Quaternion
var _finger_curl_sign: Dictionary = {}   # bone_idx -> +1.0 or -1.0 (calibrated palm-inward sign)

# Rest-pose caches in CHARACTER-ROOT space
var _crest: Dictionary = {}              # bone_idx -> Transform3D (_skel_to_char * get_bone_global_rest)
var _lrest_q: Dictionary = {}            # bone_idx -> local rest Quaternion

# Dynamically calibrated arm & leg geometry from real rest transforms
var _arm_prox_l: int = -1
var _arm_dist_l: int = -1
var _arm_prox_r: int = -1
var _arm_dist_r: int = -1
var _thigh_prox_l: int = -1
var _thigh_dist_l: int = -1
var _thigh_prox_r: int = -1
var _thigh_dist_r: int = -1

var _q_down_l: Quaternion = Quaternion.IDENTITY
var _q_down_r: Quaternion = Quaternion.IDENTITY
var _q_fore_down_l: Quaternion = Quaternion.IDENTITY
var _q_fore_down_r: Quaternion = Quaternion.IDENTITY
var _clavicle_drop_l: float = -0.105     # Natural relaxed clavicle droop (~6 deg around +Z)
var _clavicle_drop_r: float = 0.105
var _rest_foot_y: float = 0.11
var _char_height_scale: float = 1.0
var _is_flattened_hierarchy: bool = false

# Smoothed pose state (virtual FK solved transforms in character-root space)
var _smoothed_pos: Dictionary = {}       # bone_idx -> Vector3
var _smoothed_rot: Dictionary = {}       # bone_idx -> Quaternion
var _smoothed_finger_curl_l: float = IDLE_FINGER_CURL
var _smoothed_finger_curl_r: float = IDLE_FINGER_CURL

# Per-character organic phase seeding (ensures no two characters breathe/sway/glance in sync)
var _phase_seed: float = 0.0
var _contrapposto_side: float = 1.0
var _glance_freq_a: float = 0.37
var _glance_freq_b: float = 0.17

# Locomotion & expressive clocks
var _state: String = "idle"
var _idle_time: float = 0.0
var _talk_time: float = 0.0
var _norm_stride_phase: float = 0.0
var _stride_phase: float = 0.0           # Gait phase in radians [0, TAU)
var _distance_accum: float = 0.0         # Cumulative horizontal meters traveled
var _jump_time: float = 0.0
var _was_airborne: bool = false

var _smoothed_speed: float = 0.0
var _smoothed_turn_rate: float = 0.0
var _camera_look_yaw: float = 0.0
var _land_impact_strength: float = 0.0
var _roll_progress: float = 0.0
var _interact_progress: float = 0.0
var _strafe_dir: float = 0.0
var _driving_steer: float = 0.0

# Punch combat overlay
var _punch_active: bool = false
var _punch_clip: StringName = &""
var _punch_time: float = 0.0
var _punch_next_is_right: bool = false
var _punch_combo_timer: float = 0.0

# Backing parameters for auto_process mode
var _auto_planar_speed: float = 0.0
var _auto_vertical_vel: float = 0.0
var _auto_turn_rate: float = 0.0
var _auto_walk_speed: float = WALK_REF_SPEED
var _auto_sprint_speed: float = RUN_REF_SPEED


func _init() -> void:
	_seed_character_personality(null)


func _ready() -> void:
	_state = _normalize_state(default_state)
	if not _is_bound and get_parent() != null:
		var root_n: Node3D = get_parent() as Node3D
		if root_n != null:
			bind_character(root_n, true)


func _process(delta: float) -> void:
	if auto_process and _is_bound:
		update_animation(
			delta,
			_state,
			_auto_planar_speed,
			_auto_vertical_vel,
			_auto_turn_rate,
			_auto_walk_speed,
			_auto_sprint_speed,
			false
		)


## High-level character binding entry point. Auto-discovers Skeleton3D under
## character_root (supporting ARP, Rigify, Mixamo, generic humanoids) or falls
## back cleanly for unrigged static-mesh NPCs, and attaches the grounded contact shadow.
func bind_character(character_root: Node3D, snap_to_idle: bool = true) -> bool:
	if not is_instance_valid(character_root):
		return false
	var skels: Array[Node] = character_root.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		return bind_skeleton(skels[0] as Skeleton3D, snap_to_idle, character_root)

	# Graceful fallback for unrigged static-mesh NPCs (e.g. npc_casual_01.glb)
	_skeleton = null
	_model_root = character_root
	_bones.clear()
	_finger_bones_l.clear()
	_finger_bones_r.clear()
	_finger_rest_q.clear()
	_finger_curl_sign.clear()
	_crest.clear()
	_lrest_q.clear()
	_smoothed_pos.clear()
	_smoothed_rot.clear()
	_rig_type = "static_mesh"
	_char_height_scale = 1.0
	_is_flattened_hierarchy = false
	_seed_character_personality(character_root)

	var meshes: Array[Node] = character_root.find_children("*", "MeshInstance3D", true, false)
	_static_mesh_target = null
	for m: Node in meshes:
		if m.name != CONTACT_SHADOW_NAME and m is Node3D:
			_static_mesh_target = m as Node3D
			_static_mesh_base_pos = _static_mesh_target.position
			_static_mesh_base_rot = _static_mesh_target.rotation
			break

	_is_bound = true
	if enable_contact_shadow:
		ensure_contact_shadow(character_root)
	if snap_to_idle:
		reset_pose()
	return true


## Alias for bind_character() for external callers expecting setup().
func setup(character_root: Node3D, snap_to_idle: bool = true) -> bool:
	return bind_character(character_root, snap_to_idle)


## Binds this animator to a Skeleton3D (ARP, Rigify, Mixamo, or generic humanoid),
## computes its character-root space transform, inspects all bone rest transforms,
## dynamically computes exact rest-to-natural-down arm quaternions, attaches the
## grounded contact shadow, and snaps into a natural Idle pose.
func bind_skeleton(skeleton: Skeleton3D, snap_to_idle: bool = true, model_root: Node3D = null) -> bool:
	_skeleton = null
	_model_root = null
	_static_mesh_target = null
	_is_bound = false
	_rig_type = "unbound"
	_bones.clear()
	_finger_bones_l.clear()
	_finger_bones_r.clear()
	_finger_rest_q.clear()
	_finger_curl_sign.clear()
	_crest.clear()
	_lrest_q.clear()
	_smoothed_pos.clear()
	_smoothed_rot.clear()

	if not is_instance_valid(skeleton):
		return false

	_skeleton = skeleton
	_model_root = model_root
	_skel_to_char = _compute_skel_to_char_transform(skeleton, model_root)
	_char_to_skel = _skel_to_char.affine_inverse()
	_seed_character_personality(model_root if is_instance_valid(model_root) else skeleton)

	var bcount: int = skeleton.get_bone_count()
	var exact_map: Dictionary = {}
	var norm_map: Dictionary = {}

	for idx: int in range(bcount):
		var gr: Transform3D = skeleton.get_bone_global_rest(idx)
		var lr: Transform3D = skeleton.get_bone_rest(idx)
		_crest[idx] = _skel_to_char * gr
		_lrest_q[idx] = lr.basis.get_rotation_quaternion().normalized()

		var bname: String = skeleton.get_bone_name(idx)
		var low: String = bname.to_lower()
		if not _is_helper_bone_name(low):
			if not exact_map.has(low):
				exact_map[low] = idx
			var norm_name: String = _normalize_bone_lookup_name(low)
			if not norm_name.is_empty() and not norm_map.has(norm_name):
				norm_map[norm_name] = idx

		# Collect finger bones for relaxed idle curl & combat fist curl
		if _is_finger_bone_name(low) and not _is_helper_bone_name(low):
			if _is_left_bone(low):
				_finger_bones_l.append(idx)
				_finger_rest_q[idx] = _lrest_q[idx]
			elif _is_right_bone(low):
				_finger_bones_r.append(idx)
				_finger_rest_q[idx] = _lrest_q[idx]

	# Resolve canonical humanoid bone indices (case-insensitive, multi-rig)
	var used_spine_indices: Dictionary = {}
	for key: String in ARP_BONE_MAP.keys():
		var cands: Array = ARP_BONE_MAP[key]
		var found: int = _find_humanoid_bone(cands, exact_map, norm_map, used_spine_indices if key.begins_with("spine") else {})
		if found >= 0:
			_bones[key] = found
			if key.begins_with("spine"):
				used_spine_indices[found] = true

	if not _bones.has("hips") and not _bones.has("arm_stretch_l") and not _bones.has("thigh_stretch_l"):
		return false

	_rig_type = _detect_rig_type(skeleton)
	_calibrate_rig_geometry(skeleton)
	_is_bound = true

	if enable_contact_shadow:
		var shadow_parent: Node3D = _resolve_shadow_parent()
		if shadow_parent != null:
			ensure_contact_shadow(shadow_parent)

	if snap_to_idle:
		reset_pose()
	return true


func is_bound() -> bool:
	if _rig_type == "static_mesh":
		return _is_bound and is_instance_valid(_model_root)
	return _is_bound and is_instance_valid(_skeleton)


func get_skeleton() -> Skeleton3D:
	return _skeleton


func get_rig_type() -> String:
	return _rig_type


func get_resolved_bone_map() -> Dictionary:
	return _bones.duplicate()


func get_calibration_info() -> Dictionary:
	return {
		"bound": _is_bound,
		"rig_type": _rig_type,
		"bone_count": _skeleton.get_bone_count() if is_instance_valid(_skeleton) else 0,
		"resolved_bones": _bones.size(),
		"flattened_hierarchy": _is_flattened_hierarchy,
		"char_height_scale": _char_height_scale,
		"rest_foot_y": _rest_foot_y,
		"q_down_l": _q_down_l,
		"q_down_r": _q_down_r,
		"q_fore_down_l": _q_fore_down_l,
		"q_fore_down_r": _q_fore_down_r,
		"clavicle_drop_l": _clavicle_drop_l,
		"arm_prox_l": _skeleton.get_bone_name(_arm_prox_l) if is_instance_valid(_skeleton) and _arm_prox_l >= 0 else "",
		"arm_prox_r": _skeleton.get_bone_name(_arm_prox_r) if is_instance_valid(_skeleton) and _arm_prox_r >= 0 else "",
		"thigh_prox_l": _skeleton.get_bone_name(_thigh_prox_l) if is_instance_valid(_skeleton) and _thigh_prox_l >= 0 else "",
		"thigh_prox_r": _skeleton.get_bone_name(_thigh_prox_r) if is_instance_valid(_skeleton) and _thigh_prox_r >= 0 else "",
		"finger_bones_l": _finger_bones_l.size(),
		"finger_bones_r": _finger_bones_r.size(),
		"has_contact_shadow": is_instance_valid(_contact_shadow),
		"phase_seed": _phase_seed,
	}


func reset_pose() -> void:
	_idle_time = 0.0
	_talk_time = 0.0
	_norm_stride_phase = 0.0
	_stride_phase = 0.0
	_distance_accum = 0.0
	_jump_time = 0.0
	_was_airborne = false
	_smoothed_speed = 0.0
	_smoothed_turn_rate = 0.0
	_camera_look_yaw = 0.0
	_land_impact_strength = 0.0
	_roll_progress = 0.0
	_interact_progress = 0.0
	_strafe_dir = 0.0
	_driving_steer = 0.0
	_punch_active = false
	_punch_clip = &""
	_punch_time = 0.0
	_punch_next_is_right = false
	_punch_combo_timer = 0.0
	_smoothed_pos.clear()
	_smoothed_rot.clear()

	if is_bound():
		if is_instance_valid(_skeleton):
			_skeleton.reset_bone_poses()
		update_animation(0.0, _state, 0.0, 0.0, 0.0, WALK_REF_SPEED, RUN_REF_SPEED, true)


## Convenience API for Hero NPCs (Aria Blake, Jacket Man) or standalone playback.
func set_state(new_state: String, planar_speed: float = 0.0) -> void:
	var norm: String = _normalize_state(new_state)
	if norm != _state:
		_state = norm
		state_changed.emit(_state)
	_auto_planar_speed = planar_speed


func set_speed(planar_speed: float) -> void:
	var spd: float = maxf(planar_speed, 0.0)
	_auto_planar_speed = spd
	if spd < 0.08:
		if _state in ["walk", "jog", "run"]:
			set_state("idle", 0.0)
	elif spd < 3.0:
		set_state("walk", spd)
	elif spd < 5.0:
		set_state("jog", spd)
	else:
		set_state("run", spd)


func set_talking(enabled: bool, energy: float = 1.0) -> void:
	talking_energy = clampf(energy, 0.25, 1.5)
	set_state("talk" if enabled else "idle", 0.0)


func set_motion_context(look_yaw: float, roll_prog: float = 0.0, interact_prog: float = 0.0, strafe_dir: float = 0.0, driving_steer: float = 0.0) -> void:
	_camera_look_yaw = clampf(look_yaw, -MAX_HEAD_LOOK_RAD * 2.0, MAX_HEAD_LOOK_RAD * 2.0)
	_roll_progress = clampf(roll_prog, 0.0, 1.0)
	_interact_progress = clampf(interact_prog, 0.0, 1.0)
	_strafe_dir = clampf(strafe_dir, -1.0, 1.0)
	_driving_steer = clampf(driving_steer, -1.0, 1.0)


func notify_landed(impact_speed_mps: float) -> void:
	_land_impact_strength = clampf(impact_speed_mps / 10.0, 0.28, 1.0)
	_was_airborne = false


func trigger_punch(force_clip: String = "") -> String:
	if not is_bound():
		return ""
	if _punch_active and force_clip.is_empty():
		var cur_len: float = _get_punch_duration(_punch_clip)
		if _punch_time < cur_len * PUNCH_CHAIN_THRESHOLD:
			return ""

	var chosen: StringName
	if not force_clip.is_empty():
		var fc: String = force_clip.to_lower().strip_edges()
		chosen = &"punch_right" if fc == "punch_right" else &"punch_left"
	else:
		var use_right: bool = _punch_next_is_right and (_punch_combo_timer > 0.0 or _punch_active)
		chosen = &"punch_right" if use_right else &"punch_left"

	_punch_active = true
	_punch_clip = chosen
	_punch_time = 0.0
	_punch_next_is_right = (chosen == &"punch_left")
	_punch_combo_timer = PUNCH_COMBO_WINDOW
	punch_triggered.emit(String(chosen))
	return String(chosen)


func is_punching() -> bool:
	return _punch_active


func get_active_punch_clip() -> String:
	return String(_punch_clip) if _punch_active else ""


func get_stride_phase() -> float:
	return _stride_phase


func get_gait_phase() -> float:
	return _stride_phase


## Public locomotion entry point supporting BOTH calling conventions:
##   1. (delta, state: String, planar_speed: float, vertical_vel, turn_rate, walk_speed, sprint_speed, snap)
##   2. (delta, actual_speed: float, is_moving: bool, is_sprinting: bool) [V5NPCCrowdManager]
func update_locomotion(
	delta: float,
	state_or_speed: Variant = "idle",
	speed_or_moving: Variant = 0.0,
	vel_or_sprinting: Variant = 0.0,
	turn_rate: float = 0.0,
	walk_speed: float = WALK_REF_SPEED,
	sprint_speed: float = RUN_REF_SPEED,
	snap_immediately: bool = false
) -> void:
	if state_or_speed is float or state_or_speed is int:
		var spd: float = maxf(float(state_or_speed), 0.0)
		var is_moving: bool = bool(speed_or_moving) if (speed_or_moving is bool) else (spd > 0.08)
		var is_sprinting: bool = bool(vel_or_sprinting) if (vel_or_sprinting is bool) else false
		var derived_state: String = "idle"
		if is_moving:
			if is_sprinting or spd >= 4.8:
				derived_state = "run"
			elif spd >= 2.8:
				derived_state = "jog"
			else:
				derived_state = "walk"
		update_animation(delta, derived_state, spd, 0.0, turn_rate, walk_speed, sprint_speed, snap_immediately)
		return

	update_animation(
		delta,
		String(state_or_speed),
		float(speed_or_moving),
		float(vel_or_sprinting),
		turn_rate,
		walk_speed,
		sprint_speed,
		snap_immediately
	)


## Main per-frame evaluation entry point.
func update_animation(
	delta: float,
	state: String,
	planar_speed: float = 0.0,
	vertical_velocity: float = 0.0,
	turn_rate: float = 0.0,
	walk_speed: float = WALK_REF_SPEED,
	sprint_speed: float = RUN_REF_SPEED,
	snap_immediately: bool = false
) -> void:
	if not is_bound():
		return

	var norm_state: String = _normalize_state(state)
	if norm_state != _state:
		_state = norm_state
		state_changed.emit(_state)

	if norm_state == "punch_left" or norm_state == "punch_right":
		if not _punch_active or String(_punch_clip) != norm_state:
			trigger_punch(norm_state)

	var dt: float = clampf(delta, 0.0, 0.1)
	_idle_time += dt
	if norm_state == "talk":
		_talk_time += dt

	# Smooth momentum & turn rate
	if snap_immediately:
		_smoothed_speed = maxf(planar_speed, 0.0)
		_smoothed_turn_rate = clampf(turn_rate, -6.0, 6.0)
	else:
		var spd_alpha: float = 1.0 - exp(-dt / SPEED_SMOOTH_TAU)
		_smoothed_speed = lerpf(_smoothed_speed, maxf(planar_speed, 0.0), spd_alpha)
		_smoothed_turn_rate = lerpf(_smoothed_turn_rate, clampf(turn_rate, -6.0, 6.0), 1.0 - exp(-dt / 0.09))

	if _land_impact_strength > 0.0 and norm_state != "land":
		_land_impact_strength = maxf(0.0, _land_impact_strength - dt * 3.5)

	# Advance punch overlay timer
	if _punch_active:
		_punch_time += dt
		if _punch_time >= _get_punch_duration(_punch_clip):
			_punch_active = false
			_punch_clip = &""
			_punch_time = 0.0
			_punch_combo_timer = PUNCH_COMBO_WINDOW
	elif _punch_combo_timer > 0.0:
		_punch_combo_timer = maxf(0.0, _punch_combo_timer - dt)
		if _punch_combo_timer <= 0.0:
			_punch_next_is_right = false

	# Airborne clock
	var is_airborne: bool = norm_state in ["jump_takeoff", "jump", "air", "fall"]
	if is_airborne:
		if not _was_airborne:
			_jump_time = 0.0
			_was_airborne = true
		_jump_time = minf(_jump_time + dt, 1.2)
	else:
		_was_airborne = false

	# Effective horizontal ground speed
	var eff_speed: float = _smoothed_speed
	if norm_state == "walk" and eff_speed < 0.05 and planar_speed <= 0.0:
		eff_speed = walk_speed
	elif norm_state == "jog" and eff_speed < 0.05 and planar_speed <= 0.0:
		eff_speed = JOG_REF_SPEED
	elif norm_state == "run" and eff_speed < 0.05 and planar_speed <= 0.0:
		eff_speed = sprint_speed

	var loco_w: Vector4 = _compute_ground_loco_weights(norm_state, eff_speed, walk_speed, sprint_speed)
	var move_w: float = loco_w.y + loco_w.z + loco_w.w
	var is_ground_loco: bool = norm_state in ["idle", "walk", "jog", "run", "land", "punch_left", "punch_right"]

	# =========================================================================
	# TRUE STRIDE-LOCKED GAIT PHASE: gait_phase += (speed * delta * TAU) / STRIDE_LENGTH
	# Driven strictly by actual horizontal distance traveled — NEVER a fixed timer!
	# =========================================================================
	if is_ground_loco and move_w > 0.005 and eff_speed > 0.01:
		var stride_length: float = (
			loco_w.y * WALK_STRIDE_LENGTH
			+ loco_w.z * JOG_STRIDE_LENGTH
			+ loco_w.w * RUN_STRIDE_LENGTH
		) / maxf(move_w, 0.001)
		var dist_step: float = eff_speed * dt
		_distance_accum += dist_step
		_stride_phase = fposmod(_stride_phase + (dist_step * TAU) / maxf(stride_length, 0.4), TAU)
		_norm_stride_phase = _stride_phase / TAU
	elif norm_state == "crouch_walk" and eff_speed > 0.01:
		var dist_step: float = eff_speed * dt
		_distance_accum += dist_step
		_stride_phase = fposmod(_stride_phase + (dist_step * TAU) / CROUCH_STRIDE_LENGTH, TAU)
		_norm_stride_phase = _stride_phase / TAU
	elif norm_state == "strafe" and eff_speed > 0.01:
		var dist_step: float = eff_speed * dt
		_distance_accum += dist_step
		_stride_phase = fposmod(_stride_phase + (dist_step * TAU) / STRAFE_STRIDE_LENGTH, TAU)
		_norm_stride_phase = _stride_phase / TAU
	elif norm_state == "turn_left" or norm_state == "turn_right":
		var turn_step: float = maxf(absf(_smoothed_turn_rate), 1.5) * 0.45 * dt
		_stride_phase = fposmod(_stride_phase + (turn_step * TAU) / WALK_STRIDE_LENGTH, TAU)
		_norm_stride_phase = _stride_phase / TAU

	# Update grounded contact shadow scale/presence for airborne states
	_update_contact_shadow(is_airborne)

	# Static-mesh fallback path (unrigged NPCs still get stride-locked organic motion + contact shadow)
	if _rig_type == "static_mesh":
		_update_static_mesh_fallback(move_w, dt, snap_immediately)
		return

	var pose: Dictionary = _evaluate_biomechanical_pose(
		norm_state,
		eff_speed,
		vertical_velocity,
		_smoothed_turn_rate,
		loco_w
	)

	var punch_w: float = _compute_punch_blend_weight() if not is_airborne else 0.0
	var tau: float = GROUND_POSE_TAU
	if punch_w > 0.01:
		tau = PUNCH_POSE_TAU
	elif is_airborne or norm_state in ["land", "land_roll"]:
		tau = JUMP_POSE_TAU
	var blend_alpha: float = 1.0 if snap_immediately else clampf(1.0 - exp(-dt / tau), 0.0, 1.0)

	_solve_and_apply_fk(
		pose,
		blend_alpha,
		snap_immediately,
		norm_state in ["idle", "walk", "jog", "run", "talk", "land", "punch_left", "punch_right"]
	)


# =============================================================================
# Grounded Contact Shadow Decal (Soft Radial-Alpha Dark Quad at Y = 0.015m)
# =============================================================================
func ensure_contact_shadow(target_root: Node3D = null) -> MeshInstance3D:
	var parent_n: Node3D = target_root if is_instance_valid(target_root) else _resolve_shadow_parent()
	if parent_n == null:
		return null

	var existing: Node = parent_n.get_node_or_null(CONTACT_SHADOW_NAME)
	if existing is MeshInstance3D:
		_contact_shadow = existing as MeshInstance3D
		return _contact_shadow

	var shadow := MeshInstance3D.new()
	shadow.name = CONTACT_SHADOW_NAME
	shadow.position = Vector3(0.0, CONTACT_SHADOW_Y, 0.0)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var quad := QuadMesh.new()
	var sz: float = CONTACT_SHADOW_SIZE * clampf(_char_height_scale, 0.78, 1.25)
	quad.size = Vector2(sz, sz)
	quad.orientation = PlaneMesh.FACE_Y
	shadow.mesh = quad

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.38, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(0.015, 0.015, 0.02, 0.56),
		Color(0.015, 0.015, 0.02, 0.36),
		Color(0.015, 0.015, 0.02, 0.12),
		Color(0.015, 0.015, 0.02, 0.0),
	])

	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.albedo_texture = tex
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	quad.material = mat

	parent_n.add_child(shadow)
	_contact_shadow = shadow
	return _contact_shadow


func _resolve_shadow_parent() -> Node3D:
	if is_instance_valid(_model_root):
		return _model_root
	if is_instance_valid(_skeleton) and _skeleton.get_parent() is Node3D:
		return _skeleton.get_parent() as Node3D
	if get_parent() is Node3D:
		return get_parent() as Node3D
	return null


func _update_contact_shadow(is_airborne: bool) -> void:
	if not is_instance_valid(_contact_shadow):
		return
	var target_scale: float = 0.72 if is_airborne else 1.0
	_contact_shadow.scale = Vector3(target_scale, 1.0, target_scale)


func _update_static_mesh_fallback(move_w: float, dt: float, snap_immediately: bool) -> void:
	if not is_instance_valid(_static_mesh_target):
		return
	var breath: float = sin(_idle_time * IDLE_BREATH_HZ * TAU + _phase_seed)
	var mid_stance_t: float = 0.5 * (1.0 - cos(_stride_phase * 2.0))
	var walk_bob: float = lerpf(WALK_PELVIS_BOUNCE_LOW * 0.75, WALK_PELVIS_BOUNCE_HIGH * 0.85, mid_stance_t)
	var walk_sway: float = sin(_stride_phase) * 0.025
	var idle_sway: float = sin(_idle_time * 0.65 + _phase_seed) * 0.012

	var target_pos: Vector3 = _static_mesh_base_pos + Vector3(0.0, lerpf(breath * 0.003, walk_bob, move_w), 0.0)
	var target_rot: Vector3 = _static_mesh_base_rot + Vector3(
		lerpf(breath * 0.006, 0.035, move_w),
		lerpf(idle_sway * 0.6, cos(_stride_phase) * 0.04, move_w),
		lerpf(idle_sway, walk_sway, move_w)
	)
	var alpha: float = 1.0 if snap_immediately else clampf(1.0 - exp(-dt / GROUND_POSE_TAU), 0.0, 1.0)
	_static_mesh_target.position = _static_mesh_target.position.lerp(target_pos, alpha)
	_static_mesh_target.rotation = _static_mesh_target.rotation.lerp(target_rot, alpha)


# =============================================================================
# Dynamic Rest-Pose Calibration & Multi-Rig Bone Detection
# =============================================================================
func _seed_character_personality(anchor: Node) -> void:
	var h: int = get_instance_id()
	if is_instance_valid(anchor):
		h = int(h ^ anchor.get_instance_id() ^ anchor.name.hash())
	var rng := RandomNumberGenerator.new()
	rng.seed = h
	_phase_seed = rng.randf_range(0.0, TAU)
	_contrapposto_side = 1.0 if rng.randf() >= 0.5 else -1.0
	_glance_freq_a = rng.randf_range(0.28, 0.46)
	_glance_freq_b = rng.randf_range(0.13, 0.23)


func _compute_skel_to_char_transform(skeleton: Skeleton3D, model_root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = skeleton
	var depth: int = 0
	while cur != null and cur is Node3D and depth < 32:
		if cur == model_root:
			break
		if model_root == null and cur != skeleton:
			if cur is CharacterBody3D or cur.name == "CharacterVisualCarrier" or cur.get_parent() == null:
				break
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
		depth += 1
	return xf


func _is_helper_bone_name(low_name: String) -> bool:
	return (
		low_name.contains("_end_")
		or low_name.ends_with("_end")
		or low_name.begins_with("mch-")
		or low_name.begins_with("org-")
		or low_name.contains("pole")
		or low_name.contains("_ik")
		or low_name.contains("ik_")
		or low_name.begins_with("c_p_")
		or low_name.begins_with("c_stretch_")
		or low_name.contains("scale_fix")
		or low_name.contains("_twk")
	)


func _normalize_bone_lookup_name(low_name: String) -> String:
	var s: String = low_name.strip_edges()
	# Strip Mixamo / Blender / FBX namespace prefixes
	var colon_idx: int = s.rfind(":")
	if colon_idx >= 0 and colon_idx < s.length() - 1:
		s = s.substr(colon_idx + 1)
	if s.begins_with("mixamorig_"):
		s = s.substr("mixamorig_".length())
	elif s.begins_with("mixamorig1_"):
		s = s.substr("mixamorig1_".length())
	elif s.begins_with("cc_base_"):
		s = s.substr("cc_base_".length())
	elif s.begins_with("bip01_"):
		s = s.substr("bip01_".length())
	elif s.begins_with("bip01 "):
		s = s.substr("bip01 ".length())

	# Strip trailing glTF/FBX numeric suffix like "_07" or "_0130"
	var us_idx: int = s.rfind("_")
	if us_idx > 0 and us_idx < s.length() - 1:
		var tail: String = s.substr(us_idx + 1)
		if tail.is_valid_int():
			s = s.substr(0, us_idx)
	return s


func _find_humanoid_bone(
	candidates: Array,
	exact_map: Dictionary,
	norm_map: Dictionary,
	exclude_indices: Dictionary
) -> int:
	# 1. Exact case-insensitive match first
	for cand: Variant in candidates:
		var cl: String = String(cand).to_lower()
		if exact_map.has(cl):
			var idx: int = int(exact_map[cl])
			if not exclude_indices.has(idx):
				return idx

	# 2. Normalized match (handles numeric suffixes like root.x_07 and mixamorig: prefixes)
	for cand: Variant in candidates:
		var cn: String = _normalize_bone_lookup_name(String(cand).to_lower())
		if norm_map.has(cn):
			var idx: int = int(norm_map[cn])
			if not exclude_indices.has(idx):
				return idx

	return -1


func _detect_rig_type(skeleton: Skeleton3D) -> String:
	var has_arp: bool = false
	var has_rigify: bool = false
	var has_mixamo: bool = false
	for idx: int in _bones.values():
		var bn: String = skeleton.get_bone_name(int(idx)).to_lower()
		if bn.contains("stretch.l") or bn.contains("spine_01.x") or bn.begins_with("root.x"):
			has_arp = true
		elif bn.begins_with("def-"):
			has_rigify = true
		elif bn.contains("mixamorig"):
			has_mixamo = true
	if has_arp:
		return "arp"
	if has_rigify:
		return "rigify"
	if has_mixamo:
		return "mixamo"
	return "generic_humanoid"


func _calibrate_rig_geometry(skeleton: Skeleton3D) -> void:
	var hand_l: int = _bones.get("hand_l", -1)
	var fore_l: int = _bones.get("forearm_l", -1)
	if hand_l >= 0 and fore_l >= 0:
		_is_flattened_hierarchy = (skeleton.get_bone_parent(hand_l) != fore_l)
	else:
		_is_flattened_hierarchy = false

	# Character height scale in real character-root meters (normalized to 1.80m reference)
	var head_idx: int = _bones.get("head", -1)
	if head_idx >= 0 and _crest.has(head_idx):
		var head_y: float = (_crest[head_idx] as Transform3D).origin.y
		_char_height_scale = clampf(head_y / 1.64, 0.72, 1.25)
	else:
		_char_height_scale = 1.0

	var foot_l: int = _bones.get("foot_l", -1)
	if foot_l >= 0 and _crest.has(foot_l):
		_rest_foot_y = (_crest[foot_l] as Transform3D).origin.y
	else:
		_rest_foot_y = 0.11

	# Identify proximal vs distal upper-arm bone (handles split c_arm_twist_offset vs single arm_stretch)
	var arm_off_l: int = _bones.get("arm_twist_offset_l", -1)
	var arm_str_l: int = _bones.get("arm_stretch_l", -1)
	var arm_tw_l: int = _bones.get("arm_twist_l", -1)
	if arm_off_l >= 0 and arm_str_l >= 0:
		_arm_prox_l = arm_off_l
		_arm_dist_l = arm_str_l
	else:
		_arm_prox_l = arm_str_l
		_arm_dist_l = arm_tw_l

	var arm_off_r: int = _bones.get("arm_twist_offset_r", -1)
	var arm_str_r: int = _bones.get("arm_stretch_r", -1)
	var arm_tw_r: int = _bones.get("arm_twist_r", -1)
	if arm_off_r >= 0 and arm_str_r >= 0:
		_arm_prox_r = arm_off_r
		_arm_dist_r = arm_str_r
	else:
		_arm_prox_r = arm_str_r
		_arm_dist_r = arm_tw_r

	# Identify proximal (hip joint) vs distal (mid-thigh) bone using character-root Y
	var th_str_l: int = _bones.get("thigh_stretch_l", -1)
	var th_tw_l: int = _bones.get("thigh_twist_l", -1)
	if th_tw_l >= 0 and th_str_l >= 0 and (_crest[th_tw_l] as Transform3D).origin.y > (_crest[th_str_l] as Transform3D).origin.y + 0.05:
		_thigh_prox_l = th_tw_l
		_thigh_dist_l = th_str_l
	else:
		_thigh_prox_l = th_str_l
		_thigh_dist_l = th_tw_l

	var th_str_r: int = _bones.get("thigh_stretch_r", -1)
	var th_tw_r: int = _bones.get("thigh_twist_r", -1)
	if th_tw_r >= 0 and th_str_r >= 0 and (_crest[th_tw_r] as Transform3D).origin.y > (_crest[th_str_r] as Transform3D).origin.y + 0.05:
		_thigh_prox_r = th_tw_r
		_thigh_dist_r = th_str_r
	else:
		_thigh_prox_r = th_str_r
		_thigh_dist_r = th_tw_r

	# Compute EXACT rest-to-natural-down arm & forearm quaternions directly from character-root rest poses.
	# Calibrating forearm independently eliminates T-pose carrying-angle outward flare so arms hang
	# straight down close to the torso/hips (~78-82 deg shoulder adduction from T-pose).
	var fore_r: int = _bones.get("forearm_r", -1)
	var hand_r: int = _bones.get("hand_r", -1)
	_q_down_l = _compute_arm_down_quaternion(_arm_prox_l, fore_l, 1.0, 0.115, 0.015)
	_q_down_r = _compute_arm_down_quaternion(_arm_prox_r, fore_r, -1.0, 0.115, 0.015)
	_q_fore_down_l = _compute_arm_down_quaternion(fore_l, hand_l, 1.0, 0.045, 0.0) if (fore_l >= 0 and hand_l >= 0) else _q_down_l
	_q_fore_down_r = _compute_arm_down_quaternion(fore_r, hand_r, -1.0, 0.045, 0.0) if (fore_r >= 0 and hand_r >= 0) else _q_down_r

	# Calibrate subtle natural relaxed clavicle droop (~5-7 deg; avoids pinching jacket shoulders)
	var sh_l: int = _bones.get("shoulder_l", -1)
	if sh_l >= 0 and _arm_prox_l >= 0:
		var clav_span: float = ((_crest[_arm_prox_l] as Transform3D).origin - (_crest[sh_l] as Transform3D).origin).length()
		var drop_rad: float = clampf(0.065 + clav_span * 0.25, 0.08, 0.13)
		_clavicle_drop_l = -drop_rad
		_clavicle_drop_r = drop_rad
	else:
		_clavicle_drop_l = -0.105
		_clavicle_drop_r = 0.105

	# Calibrate palm-inward curl sign for every finger bone so fingers ALWAYS curl toward the palm
	_calibrate_finger_curl_signs(_finger_bones_l, 1.0)
	_calibrate_finger_curl_signs(_finger_bones_r, -1.0)


func _compute_arm_down_quaternion(
	prox_bone_idx: int,
	dist_bone_idx: int,
	side_sign: float,
	outward_clearance: float = 0.115,
	fwd_bias: float = 0.015
) -> Quaternion:
	# side_sign = +1.0 for Left (+X), -1.0 for Right (-X)
	# Natural relaxed hanging direction: straight down (-Y) with minimal hip/jacket clearance
	var target_down_dir: Vector3 = Vector3(side_sign * outward_clearance, -0.993, fwd_bias).normalized()

	var rest_seg_dir: Vector3 = Vector3(side_sign, 0.0, 0.0)
	if prox_bone_idx >= 0 and dist_bone_idx >= 0 and _crest.has(prox_bone_idx) and _crest.has(dist_bone_idx):
		var v: Vector3 = (_crest[dist_bone_idx] as Transform3D).origin - (_crest[prox_bone_idx] as Transform3D).origin
		if v.length_squared() > 1e-6:
			rest_seg_dir = v.normalized()

	return Quaternion(rest_seg_dir, target_down_dir).normalized()


func _calibrate_finger_curl_signs(finger_indices: Array[int], side_sign: float) -> void:
	for f_idx: int in finger_indices:
		var bname: String = _skeleton.get_bone_name(f_idx).to_lower()
		if not _crest.has(f_idx):
			_finger_curl_sign[f_idx] = -1.0
			continue
		var rest_basis: Basis = (_crest[f_idx] as Transform3D).basis.orthonormalized()
		# Positive rotation around local +X moves local +Y toward local +Z.
		if bname.contains("thumb"):
			# Inward thumb opposition points toward body center (-side_sign, 0, +0.35)
			var inward_dir: Vector3 = Vector3(-side_sign, 0.0, 0.35).normalized()
			_finger_curl_sign[f_idx] = 1.0 if rest_basis.z.dot(inward_dir) >= 0.0 else -1.0
		else:
			# In T-pose palms face downward (-Y). If local +Z points UP (dorsal back of hand,
			# as in ARP), negative rotation around local +X curls the finger INWARD toward the palm.
			_finger_curl_sign[f_idx] = -1.0 if rest_basis.z.dot(Vector3.UP) >= 0.0 else 1.0


# =============================================================================
# Biomechanical Gait Curve Helpers (Asymmetric Natural Human Leg Kinematics)
# =============================================================================
## Evaluates a single leg at gait phase theta:
##   theta = 0      : heel strike (forward swing peak, +28 deg hip flexion, ~6 deg knee)
##   theta = PI/2   : mid-stance (vertical support leg, ~6 deg knee, flat foot)
##   theta = PI     : toe-off / push-off (-20 deg hip extension, +14 deg plantarflexion)
##   theta = 3*PI/2 : mid-swing (52 deg knee flexion clearing floor, dorsiflexed ankle)
func _eval_leg_cycle(theta: float, pace: float, move_w: float) -> Dictionary:
	var c: float = cos(theta)
	var s: float = sin(theta)

	# 1. Asymmetric hip flexion/extension (+28 deg forward, -20 deg push-off in walk;
	#    scales naturally for jog & sprint)
	var hip_fwd: float = WALK_HIP_FLEX_FWD_RAD * (1.0 + 0.42 * pace)
	var hip_back: float = WALK_HIP_EXT_BACK_RAD * (1.0 + 0.38 * pace)
	var hip_mid: float = 0.5 * (hip_fwd - hip_back)
	var hip_half: float = 0.5 * (hip_fwd + hip_back)
	var hip_flex: float = (hip_mid + hip_half * c) * move_w
	# In character-root space, thigh.x < 0 swings forward (+Z)
	var thigh_x: float = -hip_flex

	# 2. Asymmetric knee flexion:
	#    - Stance (0..PI): nearly straight 6 deg + gentle loading-response cushion (~4 deg)
	#    - Swing (PI..2*PI): bends cleanly to 52 deg in walk (78+ deg in jog/run) so feet lift cleanly
	var swing_wave: float = maxf(0.0, -sin(theta - 0.16))
	var swing_curve: float = pow(swing_wave, 1.28)
	var stance_load: float = maxf(0.0, sin(theta * 2.0)) if (s > 0.0 and c > 0.0) else 0.0
	var knee_swing_peak: float = WALK_KNEE_SWING_RAD + 0.52 * pace
	var knee_bend: float = (
		WALK_KNEE_STANCE_RAD
		+ stance_load * 0.075 * move_w
		+ swing_curve * (knee_swing_peak - WALK_KNEE_STANCE_RAD) * move_w
	)

	# 3. Ankle plantar/dorsiflexion (±14 deg in walk):
	#    - Heel strike (0): dorsiflexed (-10 to -14 deg)
	#    - Push-off (PI): plantarflexed (+14 deg)
	#    - Mid-swing (3*PI/2): dorsiflexed for toe clearance
	var ankle_x: float = WALK_ANKLE_AMP_RAD * (1.0 + 0.25 * pace) * (-cos(theta - 0.32)) * move_w
	# Toe dorsiflexion during push-off (theta ~ PI)
	var toe_push: float = maxf(0.0, -c)
	var toe_x: float = -toe_push * (0.32 + 0.18 * pace) * move_w

	return {
		"thigh_x": thigh_x,
		"knee_bend": knee_bend,
		"ankle_x": ankle_x,
		"toe_x": toe_x,
	}


# =============================================================================
# Biomechanical Pose Evaluation (Idle, Walk, Jog, Sprint, Jump, Punch, Talking)
# =============================================================================
func _evaluate_biomechanical_pose(
	state: String,
	speed: float,
	vertical_vel: float,
	turn_rate: float,
	loco_w: Vector4
) -> Dictionary:
	var turn_bank: float = clampf(-turn_rate * 0.032, -MAX_TURN_BANK_RAD, MAX_TURN_BANK_RAD)
	var look_yaw: float = clampf(turn_rate * 0.07 + _camera_look_yaw * 0.50, -MAX_HEAD_LOOK_RAD, MAX_HEAD_LOOK_RAD)

	var p: Dictionary = {
		"hips_offset": Vector3.ZERO,
		"hips_rot": Vector3.ZERO,
		"spine_rot": Vector3.ZERO,
		"spine1_rot": Vector3.ZERO,
		"spine2_rot": Vector3.ZERO,
		"neck_rot": Vector3.ZERO,
		"head_rot": Vector3.ZERO,
		"shoulder_l_rot": Vector3(0.0, 0.0, _clavicle_drop_l),
		"shoulder_r_rot": Vector3(0.0, 0.0, _clavicle_drop_r),
		# Arm rotations in HANGING-BODY space (applied AFTER Q_down):
		#   x < 0 swings arm FORWARD (+Z); x > 0 swings arm BACKWARD (-Z)
		#   z > 0 abducts LEFT arm outward (+X); z < 0 abducts RIGHT arm outward (-X)
		"arm_l_rot": Vector3(-IDLE_ARM_FWD_PITCH_RAD, 0.0, 0.0),
		"arm_r_rot": Vector3(-IDLE_ARM_FWD_PITCH_RAD, 0.0, 0.0),
		# Elbow bend > 0 bends forearm FORWARD (+Z) along anatomical hinge!
		"elbow_l_bend": IDLE_ELBOW_BEND_RAD,
		"elbow_r_bend": IDLE_ELBOW_BEND_RAD,
		# Relaxed forearm pronation: L < 0, R > 0 turns palms inward/slightly back toward thighs
		"forearm_l_twist": -IDLE_FOREARM_PRONATION_RAD,
		"forearm_r_twist": IDLE_FOREARM_PRONATION_RAD,
		"hand_l_rot": Vector3(0.03, 0.0, -0.06),
		"hand_r_rot": Vector3(0.03, 0.0, 0.06),
		# Legs: thigh x < 0 swings FORWARD (+Z); knee_bend > 0 bends BACKWARD (-Z)
		"thigh_l_rot": Vector3.ZERO,
		"thigh_r_rot": Vector3.ZERO,
		"knee_l_bend": IDLE_STANCE_KNEE_RAD,
		"knee_r_bend": IDLE_STANCE_KNEE_RAD,
		"foot_l_rot": Vector3.ZERO,
		"foot_r_rot": Vector3.ZERO,
		"toe_l_rot": Vector3.ZERO,
		"toe_r_rot": Vector3.ZERO,
		"finger_curl_l": IDLE_FINGER_CURL,
		"finger_curl_r": IDLE_FINGER_CURL,
	}

	match state:
		"idle", "walk", "jog", "run", "land", "punch_left", "punch_right":
			var move_w: float = clampf(loco_w.y + loco_w.z + loco_w.w, 0.0, 1.0)
			var idle_w: float = 1.0 - move_w
			# pace = 0.0 at pure walk, ~0.55 at jog, ~1.0 at full sprint
			var pace: float = clampf(loco_w.z * 0.55 + loco_w.w * 1.05, 0.0, 1.15)

			# --- Organic Seeded Idle Rhythms (Zero Robotic Freeze) ---
			# 0.28 Hz slow chest breathing with natural subtle inhale/exhale asymmetry
			var breath_arg: float = _idle_time * IDLE_BREATH_HZ * TAU + _phase_seed
			var breath: float = sin(breath_arg) + 0.16 * sin(breath_arg * 2.0 - 0.6)
			# Slow asymmetric contrapposto weight shift (~0.11 Hz + seeded natural hip bias)
			var weight_shift: float = _contrapposto_side * 0.45 + 0.55 * sin(_idle_time * 0.68 + _phase_seed * 1.37)
			# Unique slow organic head micro-glances (no two NPCs glance in sync)
			var glance_yaw: float = (
				sin(_idle_time * _glance_freq_a + _phase_seed * 1.73) * 0.11
				+ sin(_idle_time * _glance_freq_b + _phase_seed * 2.41) * 0.06
			)
			var glance_pitch: float = sin(_idle_time * (_glance_freq_b * 1.25) + _phase_seed * 0.91) * 0.032
			var glance_tilt: float = sin(_idle_time * (_glance_freq_b * 0.85) + _phase_seed * 2.05) * 0.025

			# --- True Stride-Locked Walk/Jog/Run Kinematics ---
			var ph: float = _stride_phase
			var c: float = cos(ph)   # +1 at L heel strike, -1 at R heel strike
			var s: float = sin(ph)   # +1 at L mid-stance, -1 at R mid-stance
			# Smooth 2x vertical bounce: 0.0 at heel strike (ph=0,PI), 1.0 at mid-stance (ph=PI/2,3PI/2)
			var mid_stance_t: float = 0.5 * (1.0 - cos(ph * 2.0))
			var walk_bob_y: float = lerpf(
				WALK_PELVIS_BOUNCE_LOW * (1.0 + 0.45 * pace),
				WALK_PELVIS_BOUNCE_HIGH * (1.0 + 0.55 * pace),
				mid_stance_t
			)
			var idle_bob_y: float = -0.010 + breath * 0.0035
			var bob_y: float = lerpf(idle_bob_y, walk_bob_y, move_w) * _char_height_scale

			# Lateral weight transfer over stance leg (+X is Left)
			var hip_lat: float = lerpf(
				weight_shift * 0.016,
				s * (0.020 + 0.008 * pace),
				move_w
			) * _char_height_scale

			# Pelvic yaw twist (±7 deg in walk), counter-rotating chest (±8 deg opposite pelvis!)
			var hip_yaw: float = -c * WALK_PELVIS_YAW_RAD * (1.0 + 0.42 * pace) * move_w
			var chest_yaw: float = c * WALK_CHEST_COUNTER_YAW_RAD * (1.0 + 0.45 * pace) * move_w
			# Subtle swing-side hip drop (±3.5 deg): when L is in stance (s > 0), R hip drops (+Z roll)
			var hip_drop_roll: float = s * WALK_PELVIS_DROP_RAD * (1.0 + 0.25 * pace) * move_w
			var idle_hip_tilt: float = weight_shift * 0.026 * idle_w
			var fwd_lean: float = lerpf(0.012, 0.038 + 0.14 * pace, move_w)

			p["hips_offset"] = Vector3(hip_lat, bob_y, 0.0)
			p["hips_rot"] = Vector3(
				fwd_lean * 0.28,
				hip_yaw + weight_shift * 0.028 * idle_w,
				hip_drop_roll + idle_hip_tilt + turn_bank * 0.40
			)
			# Spine counter-rotates smoothly opposite pelvis (+8 deg total across spine -> spine2)
			p["spine_rot"] = Vector3(
				fwd_lean * 0.26 + breath * 0.010 * idle_w,
				chest_yaw * 0.30 - weight_shift * 0.014 * idle_w,
				-hip_drop_roll * 0.35 - idle_hip_tilt * 0.45 + turn_bank * 0.25
			)
			p["spine1_rot"] = Vector3(
				fwd_lean * 0.24 + breath * 0.015 * idle_w,
				chest_yaw * 0.35 - weight_shift * 0.010 * idle_w,
				-hip_drop_roll * 0.30 - idle_hip_tilt * 0.35 + turn_bank * 0.20
			)
			p["spine2_rot"] = Vector3(
				fwd_lean * 0.20 + breath * 0.014 * idle_w,
				chest_yaw * 0.35,
				-hip_drop_roll * 0.20 - idle_hip_tilt * 0.20 + turn_bank * 0.15
			)

			# Head stabilization (counters ~65% of chest yaw) + organic slow look-around
			var head_look_y: float = look_yaw + glance_yaw * lerpf(1.0, 0.32, move_w)
			var head_look_x: float = glance_pitch * lerpf(1.0, 0.30, move_w)
			var head_look_z: float = glance_tilt * lerpf(1.0, 0.25, move_w)
			p["neck_rot"] = Vector3(
				-fwd_lean * 0.36 + head_look_x * 0.40,
				head_look_y * 0.40 - chest_yaw * 0.32,
				head_look_z * 0.40
			)
			p["head_rot"] = Vector3(
				-fwd_lean * 0.32 + breath * 0.006 * idle_w + head_look_x * 0.60,
				head_look_y * 0.60 - chest_yaw * 0.35,
				head_look_z * 0.60
			)

			# Shoulders dropped naturally with gentle breathing rise & gait counter-yaw
			var clav_breath: float = breath * 0.016 * idle_w
			var clav_asym: float = weight_shift * 0.012 * idle_w
			p["shoulder_l_rot"] = Vector3(0.0, c * 0.045 * move_w, _clavicle_drop_l + clav_breath - clav_asym)
			p["shoulder_r_rot"] = Vector3(0.0, -c * 0.045 * move_w, _clavicle_drop_r - clav_breath - clav_asym)

			# Opposite-phase arm swing (±22 deg shoulder in walk, scaling up for jog/run)
			# In idle: arms hang naturally straight down close to torso/hips with 5 deg forward pitch
			# and ZERO outward A-pose flare; smooth blend into walk/jog/run swing.
			var arm_amp: float = WALK_ARM_SWING_RAD * (1.0 + 0.85 * pace) * move_w
			var arm_abduct: float = (0.016 + 0.042 * pace) * move_w
			var idle_arm_pitch: float = -IDLE_ARM_FWD_PITCH_RAD + breath * 0.008
			p["arm_l_rot"] = Vector3(
				c * arm_amp + idle_arm_pitch * idle_w,
				0.04 * move_w,
				arm_abduct
			)
			p["arm_r_rot"] = Vector3(
				-c * arm_amp + idle_arm_pitch * idle_w,
				-0.04 * move_w,
				-arm_abduct
			)

			# Dynamic elbow flex: 12 deg natural relaxed bend in idle (10-14 deg); 12-32 deg dynamic
			# flex in walk (flexes more on forward swing, relaxes on backswing), pumping higher in jog/run.
			var fwd_l_t: float = 0.5 * (1.0 - c)   # 1.0 when Left arm is forward
			var fwd_r_t: float = 0.5 * (1.0 + c)   # 1.0 when Right arm is forward
			var walk_elbow_min: float = WALK_ELBOW_MIN_RAD + 0.52 * pace
			var walk_elbow_max: float = WALK_ELBOW_MAX_RAD + 0.68 * pace
			var idle_elbow: float = IDLE_ELBOW_BEND_RAD + breath * 0.012
			p["elbow_l_bend"] = lerpf(idle_elbow, lerpf(walk_elbow_min, walk_elbow_max, fwd_l_t), move_w)
			p["elbow_r_bend"] = lerpf(idle_elbow, lerpf(walk_elbow_min, walk_elbow_max, fwd_r_t), move_w)

			# Natural forearm pronation so palms face gently inward toward thighs (never flat forward/down)
			var pronation_amp: float = lerpf(IDLE_FOREARM_PRONATION_RAD, IDLE_FOREARM_PRONATION_RAD * 0.55, move_w)
			p["forearm_l_twist"] = -pronation_amp - 0.018 * breath * idle_w
			p["forearm_r_twist"] = pronation_amp + 0.018 * breath * idle_w

			# Relaxed wrist alignment (slight gravity ulnar ease) & natural curled fingers (18-32 deg)
			p["hand_l_rot"] = Vector3(0.03 * idle_w, 0.0, -0.06)
			p["hand_r_rot"] = Vector3(0.03 * idle_w, 0.0, 0.06)
			p["finger_curl_l"] = lerpf(IDLE_FINGER_CURL, 0.52 + 0.28 * pace, move_w)
			p["finger_curl_r"] = lerpf(IDLE_FINGER_CURL, 0.52 + 0.28 * pace, move_w)

			# Asymmetric Biomechanical Leg Kinematics (Left = ph, Right = ph + PI)
			var leg_l: Dictionary = _eval_leg_cycle(ph, pace, move_w)
			var leg_r: Dictionary = _eval_leg_cycle(ph + PI, pace, move_w)

			# Subtle contrapposto knee ease in idle (relaxed non-weight-bearing knee 3-4 deg softer)
			var soft_l: float = clampf(maxf(0.0, -weight_shift), 0.0, 1.0)
			var soft_r: float = clampf(maxf(0.0, weight_shift), 0.0, 1.0)
			var idle_knee_l: float = IDLE_STANCE_KNEE_RAD + soft_l * IDLE_RELAX_KNEE_DELTA_RAD * idle_w
			var idle_knee_r: float = IDLE_STANCE_KNEE_RAD + soft_r * IDLE_RELAX_KNEE_DELTA_RAD * idle_w
			var idle_thigh_l_x: float = -soft_l * 0.034 * idle_w
			var idle_thigh_r_x: float = -soft_r * 0.034 * idle_w

			p["thigh_l_rot"] = Vector3(float(leg_l["thigh_x"]) + idle_thigh_l_x, 0.02 * idle_w, 0.028 * idle_w)
			p["thigh_r_rot"] = Vector3(float(leg_r["thigh_x"]) + idle_thigh_r_x, -0.02 * idle_w, -0.028 * idle_w)
			p["knee_l_bend"] = lerpf(idle_knee_l, float(leg_l["knee_bend"]), move_w)
			p["knee_r_bend"] = lerpf(idle_knee_r, float(leg_r["knee_bend"]), move_w)
			p["foot_l_rot"] = Vector3(float(leg_l["ankle_x"]), 0.0, 0.0)
			p["foot_r_rot"] = Vector3(float(leg_r["ankle_x"]), 0.0, 0.0)
			p["toe_l_rot"] = Vector3(float(leg_l["toe_x"]), 0.0, 0.0)
			p["toe_r_rot"] = Vector3(float(leg_r["toe_x"]), 0.0, 0.0)

			if state == "land" or _land_impact_strength > 0.02:
				var imp: float = _land_impact_strength if _land_impact_strength > 0.02 else 0.45
				p["hips_offset"] = (p["hips_offset"] as Vector3) + Vector3(0.0, -0.15 * imp * _char_height_scale, 0.0)
				p["hips_rot"] = (p["hips_rot"] as Vector3) + Vector3(0.10 * imp, 0.0, 0.0)
				p["spine_rot"] = (p["spine_rot"] as Vector3) + Vector3(0.08 * imp, 0.0, 0.0)
				p["thigh_l_rot"] = (p["thigh_l_rot"] as Vector3) + Vector3(-0.38 * imp, 0.0, 0.0)
				p["thigh_r_rot"] = (p["thigh_r_rot"] as Vector3) + Vector3(-0.38 * imp, 0.0, 0.0)
				p["knee_l_bend"] = float(p["knee_l_bend"]) + 0.72 * imp
				p["knee_r_bend"] = float(p["knee_r_bend"]) + 0.72 * imp
				p["foot_l_rot"] = (p["foot_l_rot"] as Vector3) + Vector3(-0.28 * imp, 0.0, 0.0)
				p["foot_r_rot"] = (p["foot_r_rot"] as Vector3) + Vector3(-0.28 * imp, 0.0, 0.0)
				p["arm_l_rot"] = (p["arm_l_rot"] as Vector3) + Vector3(0.0, 0.0, 0.20 * imp)
				p["arm_r_rot"] = (p["arm_r_rot"] as Vector3) + Vector3(0.0, 0.0, -0.20 * imp)

			var pw: float = _compute_punch_blend_weight()
			if pw > 0.001:
				var p_len: float = maxf(_get_punch_duration(_punch_clip), 0.1)
				var p_norm: float = clampf(_punch_time / p_len, 0.0, 1.0)
				var strike_arc: float = sin(clampf(p_norm * 1.45, 0.0, 1.0) * PI)
				var is_right: bool = (_punch_clip == &"punch_right")
				var twist_sign: float = 1.0 if is_right else -1.0

				p["hips_rot"] = (p["hips_rot"] as Vector3).lerp(Vector3(0.08, twist_sign * 0.28 * strike_arc, 0.0), pw)
				p["spine_rot"] = (p["spine_rot"] as Vector3).lerp(Vector3(0.06, twist_sign * 0.22 * strike_arc, 0.0), pw)
				p["spine1_rot"] = (p["spine1_rot"] as Vector3).lerp(Vector3(0.06, twist_sign * 0.24 * strike_arc, 0.0), pw)
				p["spine2_rot"] = (p["spine2_rot"] as Vector3).lerp(Vector3(0.10 * strike_arc, twist_sign * 0.28 * strike_arc, 0.0), pw)
				p["head_rot"] = (p["head_rot"] as Vector3).lerp(Vector3(-0.04, -twist_sign * 0.42 * strike_arc, 0.0), pw)
				p["finger_curl_l"] = lerpf(float(p["finger_curl_l"]), 0.95, pw)
				p["finger_curl_r"] = lerpf(float(p["finger_curl_r"]), 0.95, pw)

				if is_right:
					p["arm_r_rot"] = (p["arm_r_rot"] as Vector3).lerp(Vector3(-1.45 * strike_arc - 0.25, 0.18 * strike_arc, -0.10), pw)
					p["elbow_r_bend"] = lerpf(float(p["elbow_r_bend"]), 0.12 + 1.05 * (1.0 - strike_arc), pw)
					p["arm_l_rot"] = (p["arm_l_rot"] as Vector3).lerp(Vector3(-0.62, -0.18, 0.08), pw)
					p["elbow_l_bend"] = lerpf(float(p["elbow_l_bend"]), 1.38, pw)
				else:
					p["arm_l_rot"] = (p["arm_l_rot"] as Vector3).lerp(Vector3(-1.40 * strike_arc - 0.22, -0.16 * strike_arc, 0.10), pw)
					p["elbow_l_bend"] = lerpf(float(p["elbow_l_bend"]), 0.12 + 1.00 * (1.0 - strike_arc), pw)
					p["arm_r_rot"] = (p["arm_r_rot"] as Vector3).lerp(Vector3(-0.62, 0.18, -0.08), pw)
					p["elbow_r_bend"] = lerpf(float(p["elbow_r_bend"]), 1.38, pw)

		"talk":
			var t: float = _talk_time + _phase_seed * 0.5
			var e: float = talking_energy
			var breath: float = sin(_idle_time * IDLE_BREATH_HZ * TAU + _phase_seed)
			var sway: float = sin(t * 0.85)
			var g_r: float = sin(t * 2.35) * 0.5 + 0.5
			var g_l: float = sin(t * 1.75 + 1.8) * 0.5 + 0.5
			var nod: float = sin(t * 3.1) * 0.065 * e
			var head_tilt: float = sin(t * 1.15) * 0.08 * e

			p["hips_offset"] = Vector3(sway * 0.012 * _char_height_scale, (-0.012 + breath * 0.004) * _char_height_scale, 0.0)
			p["hips_rot"] = Vector3(0.02, sway * 0.05, sway * 0.02)
			p["spine_rot"] = Vector3(0.025 + breath * 0.01, -sway * 0.03, -sway * 0.012)
			p["spine1_rot"] = Vector3(0.02 + breath * 0.012, sin(t * 1.3) * 0.04 * e, 0.0)
			p["spine2_rot"] = Vector3(0.015 + breath * 0.01, sin(t * 1.3) * 0.05 * e, 0.0)
			p["neck_rot"] = Vector3(nod * 0.45, look_yaw * 0.35 + sin(t * 0.9) * 0.06, head_tilt * 0.4)
			p["head_rot"] = Vector3(nod * 0.65, look_yaw * 0.55 + sin(t * 0.9) * 0.09, head_tilt * 0.6)

			p["shoulder_l_rot"] = Vector3(0.0, 0.03 * g_l * e, _clavicle_drop_l + 0.04 * g_l)
			p["shoulder_r_rot"] = Vector3(0.0, -0.04 * g_r * e, _clavicle_drop_r - 0.05 * g_r)
			p["arm_r_rot"] = Vector3(-0.22 - 0.34 * g_r * e, 0.14 * g_r * e, -0.10 - 0.12 * sin(t * 1.4) * e)
			p["elbow_r_bend"] = 0.65 + 0.58 * g_r * e
			p["forearm_r_twist"] = 0.35 * g_r * e
			p["hand_r_rot"] = Vector3(-0.12 * g_r * e, 0.0, 0.14 * sin(t * 2.35) * e)

			p["arm_l_rot"] = Vector3(-0.14 - 0.24 * g_l * e, -0.10 * g_l * e, 0.08 + 0.08 * sin(t * 1.1) * e)
			p["elbow_l_bend"] = 0.48 + 0.46 * g_l * e
			p["forearm_l_twist"] = -0.25 * g_l * e
			p["hand_l_rot"] = Vector3(-0.08 * g_l * e, 0.0, -0.10 * sin(t * 1.75) * e)

			p["thigh_l_rot"] = Vector3(-0.02, 0.0, 0.03)
			p["thigh_r_rot"] = Vector3(0.02, 0.0, -0.03)
			p["knee_l_bend"] = 0.08
			p["knee_r_bend"] = 0.08
			p["finger_curl_l"] = 0.14
			p["finger_curl_r"] = 0.12

		"jump_takeoff":
			p["hips_offset"] = Vector3(0.0, -0.14 * _char_height_scale, 0.0)
			p["hips_rot"] = Vector3(0.14, 0.0, 0.0)
			p["spine_rot"] = Vector3(0.10, 0.0, 0.0)
			p["spine1_rot"] = Vector3(0.08, 0.0, 0.0)
			p["neck_rot"] = Vector3(-0.14, 0.0, 0.0)
			p["head_rot"] = Vector3(-0.12, look_yaw * 0.4, 0.0)
			p["arm_l_rot"] = Vector3(0.45, 0.0, 0.12)
			p["arm_r_rot"] = Vector3(0.45, 0.0, -0.12)
			p["elbow_l_bend"] = 0.55
			p["elbow_r_bend"] = 0.55
			p["thigh_l_rot"] = Vector3(-0.48, 0.0, 0.03)
			p["thigh_r_rot"] = Vector3(-0.42, 0.0, -0.03)
			p["knee_l_bend"] = 0.88
			p["knee_r_bend"] = 0.82
			p["foot_l_rot"] = Vector3(-0.34, 0.0, 0.0)
			p["foot_r_rot"] = Vector3(-0.30, 0.0, 0.0)

		"jump", "air", "fall":
			var is_falling: bool = (state == "fall") or (vertical_vel < -0.9)
			if is_falling:
				p["hips_offset"] = Vector3(0.0, 0.02 * _char_height_scale, 0.0)
				p["hips_rot"] = Vector3(0.06, 0.0, turn_bank * 0.4)
				p["spine_rot"] = Vector3(0.05, 0.0, 0.0)
				p["spine1_rot"] = Vector3(0.05, 0.0, 0.0)
				p["head_rot"] = Vector3(0.10, look_yaw * 0.5, 0.0)
				p["arm_l_rot"] = Vector3(-0.48, 0.0, 0.42)
				p["arm_r_rot"] = Vector3(-0.48, 0.0, -0.42)
				p["elbow_l_bend"] = 0.62
				p["elbow_r_bend"] = 0.62
				p["thigh_l_rot"] = Vector3(-0.28, 0.0, 0.05)
				p["thigh_r_rot"] = Vector3(-0.14, 0.0, -0.05)
				p["knee_l_bend"] = 0.42
				p["knee_r_bend"] = 0.28
				p["foot_l_rot"] = Vector3(0.20, 0.0, 0.0)
				p["foot_r_rot"] = Vector3(0.16, 0.0, 0.0)
			else:
				p["hips_offset"] = Vector3(0.0, 0.06 * _char_height_scale, 0.0)
				p["hips_rot"] = Vector3(-0.08, 0.0, turn_bank * 0.4)
				p["spine_rot"] = Vector3(0.08, 0.0, 0.0)
				p["spine1_rot"] = Vector3(0.06, 0.0, 0.0)
				p["head_rot"] = Vector3(-0.08, look_yaw * 0.5, 0.0)
				p["arm_l_rot"] = Vector3(-0.85, 0.0, 0.28)
				p["arm_r_rot"] = Vector3(-0.65, 0.0, -0.28)
				p["elbow_l_bend"] = 0.88
				p["elbow_r_bend"] = 0.78
				p["thigh_l_rot"] = Vector3(-0.76, 0.0, 0.04)
				p["thigh_r_rot"] = Vector3(0.18, 0.0, -0.04)
				p["knee_l_bend"] = 1.05
				p["knee_r_bend"] = 0.45
				p["foot_l_rot"] = Vector3(0.22, 0.0, 0.0)
				p["foot_r_rot"] = Vector3(0.30, 0.0, 0.0)

		"crouch":
			var breath: float = sin(_idle_time * IDLE_BREATH_HZ * TAU + _phase_seed)
			p["hips_offset"] = Vector3(0.0, (-0.26 + breath * 0.005) * _char_height_scale, 0.0)
			p["hips_rot"] = Vector3(0.18, 0.04, 0.0)
			p["spine_rot"] = Vector3(0.10 + breath * 0.01, -0.02, 0.0)
			p["spine1_rot"] = Vector3(0.10 + breath * 0.01, -0.02, 0.0)
			p["spine2_rot"] = Vector3(0.08 + breath * 0.012, 0.0, 0.0)
			p["neck_rot"] = Vector3(-0.22, look_yaw * 0.4, 0.0)
			p["head_rot"] = Vector3(-0.22, look_yaw * 0.6, 0.0)
			p["arm_l_rot"] = Vector3(-0.32, 0.08, 0.10)
			p["arm_r_rot"] = Vector3(-0.26, -0.08, -0.10)
			p["elbow_l_bend"] = 0.85
			p["elbow_r_bend"] = 0.80
			p["thigh_l_rot"] = Vector3(-0.78, 0.08, 0.06)
			p["thigh_r_rot"] = Vector3(-0.55, -0.08, -0.06)
			p["knee_l_bend"] = 1.18
			p["knee_r_bend"] = 1.05
			p["foot_l_rot"] = Vector3(-0.48, 0.0, 0.0)
			p["foot_r_rot"] = Vector3(-0.42, 0.0, 0.0)

		"crouch_walk":
			var cr_r: float = clampf(speed / maxf(WALK_REF_SPEED, 0.1), 0.25, 0.90)
			var ph: float = _stride_phase
			var c: float = cos(ph)
			var s: float = sin(ph)
			var dbl: float = -cos(ph * 2.0)
			p["hips_offset"] = Vector3(s * 0.024 * cr_r, -0.27 + dbl * 0.016 * cr_r, 0.0) * _char_height_scale
			p["hips_rot"] = Vector3(0.20, -c * 0.10 * cr_r, s * 0.05 * cr_r + turn_bank * 0.3)
			p["spine_rot"] = Vector3(0.11, c * 0.04 * cr_r, -s * 0.02 * cr_r)
			p["spine1_rot"] = Vector3(0.11, c * 0.05 * cr_r, -s * 0.02 * cr_r)
			p["spine2_rot"] = Vector3(0.09, c * 0.05 * cr_r, -s * 0.02 * cr_r)
			p["neck_rot"] = Vector3(-0.24, -c * 0.03 * cr_r + look_yaw * 0.4, 0.0)
			p["head_rot"] = Vector3(-0.24, -c * 0.03 * cr_r + look_yaw * 0.5, 0.0)
			p["arm_l_rot"] = Vector3(c * 0.32 * cr_r - 0.28, 0.06, 0.10)
			p["arm_r_rot"] = Vector3(-c * 0.32 * cr_r - 0.28, -0.06, -0.10)
			p["elbow_l_bend"] = 0.92
			p["elbow_r_bend"] = 0.92
			p["thigh_l_rot"] = Vector3(-0.68 - c * 0.45 * cr_r, 0.06, 0.05)
			p["thigh_r_rot"] = Vector3(-0.68 + c * 0.45 * cr_r, -0.06, -0.05)
			p["knee_l_bend"] = 1.12 + maxf(0.0, -s) * 0.38 * cr_r
			p["knee_r_bend"] = 1.12 + maxf(0.0, s) * 0.38 * cr_r
			p["foot_l_rot"] = Vector3(-0.45 - c * 0.18 * cr_r, 0.0, 0.0)
			p["foot_r_rot"] = Vector3(-0.45 + c * 0.18 * cr_r, 0.0, 0.0)

		"strafe":
			var step: float = sin(_stride_phase)
			var dbl: float = -cos(_stride_phase * 2.0)
			p["hips_offset"] = Vector3(-_strafe_dir * 0.03, dbl * 0.02 - 0.02, 0.0) * _char_height_scale
			p["hips_rot"] = Vector3(0.06, -_strafe_dir * 0.24, -_strafe_dir * 0.08)
			p["spine_rot"] = Vector3(0.05, _strafe_dir * 0.08, _strafe_dir * 0.03)
			p["spine1_rot"] = Vector3(0.05, _strafe_dir * 0.08, _strafe_dir * 0.02)
			p["spine2_rot"] = Vector3(0.04, _strafe_dir * 0.08, 0.0)
			p["neck_rot"] = Vector3(-0.06, _strafe_dir * 0.04, 0.0)
			p["head_rot"] = Vector3(-0.06, _strafe_dir * 0.06, 0.0)
			p["arm_l_rot"] = Vector3(-0.32 - step * 0.18, 0.0, 0.14)
			p["arm_r_rot"] = Vector3(-0.32 + step * 0.18, 0.0, -0.14)
			p["elbow_l_bend"] = 0.85
			p["elbow_r_bend"] = 0.85
			p["thigh_l_rot"] = Vector3(-0.18 + step * 0.22, 0.0, maxf(0.0, step * _strafe_dir) * 0.34)
			p["thigh_r_rot"] = Vector3(-0.18 - step * 0.22, 0.0, -maxf(0.0, -step * _strafe_dir) * 0.34)
			p["knee_l_bend"] = 0.30 + maxf(0.0, step) * 0.35
			p["knee_r_bend"] = 0.30 + maxf(0.0, -step) * 0.35

		"turn_left", "turn_right":
			var dir_sign: float = 1.0 if state == "turn_left" else -1.0
			var step: float = sin(_stride_phase)
			p["hips_offset"] = Vector3(0.0, (absf(step) * 0.015 - 0.01) * _char_height_scale, 0.0)
			p["hips_rot"] = Vector3(0.02, dir_sign * 0.16 * step, -dir_sign * 0.04)
			p["spine_rot"] = Vector3(0.02, dir_sign * 0.08, 0.0)
			p["spine1_rot"] = Vector3(0.02, dir_sign * 0.08, 0.0)
			p["spine2_rot"] = Vector3(0.02, dir_sign * 0.10, 0.0)
			p["neck_rot"] = Vector3(0.0, dir_sign * 0.14, 0.0)
			p["head_rot"] = Vector3(0.0, dir_sign * 0.18, 0.0)
			p["arm_l_rot"] = Vector3(step * 0.18, 0.0, 0.0)
			p["arm_r_rot"] = Vector3(-step * 0.18, 0.0, 0.0)
			p["elbow_l_bend"] = 0.40
			p["elbow_r_bend"] = 0.40
			p["thigh_l_rot"] = Vector3(-step * 0.20, 0.0, 0.0)
			p["thigh_r_rot"] = Vector3(step * 0.20, 0.0, 0.0)
			p["knee_l_bend"] = 0.15 + maxf(0.0, step) * 0.35
			p["knee_r_bend"] = 0.15 + maxf(0.0, -step) * 0.35

		"interact":
			var reach: float = sin(_interact_progress * PI)
			p["hips_offset"] = Vector3(0.0, -0.04 * reach * _char_height_scale, 0.0)
			p["hips_rot"] = Vector3(0.06 * reach, -0.08 * reach, 0.0)
			p["spine_rot"] = Vector3(0.06 * reach, -0.06 * reach, 0.0)
			p["spine1_rot"] = Vector3(0.06 * reach, -0.06 * reach, 0.0)
			p["spine2_rot"] = Vector3(0.06 * reach, -0.08 * reach, 0.0)
			p["neck_rot"] = Vector3(0.04 * reach, 0.05 * reach, 0.0)
			p["head_rot"] = Vector3(0.06 * reach, 0.06 * reach, 0.0)
			p["arm_r_rot"] = Vector3(-1.10 * reach, 0.0, -0.08)
			p["elbow_r_bend"] = 0.45 + 0.35 * reach
			p["arm_l_rot"] = Vector3(-0.18 * reach, 0.0, 0.0)
			p["elbow_l_bend"] = 0.38

		"driving":
			p["hips_offset"] = Vector3(0.0, -0.34 * _char_height_scale, 0.0)
			p["hips_rot"] = Vector3(-0.16, 0.0, -_driving_steer * 0.05)
			p["spine_rot"] = Vector3(-0.06, _driving_steer * 0.04, 0.0)
			p["spine1_rot"] = Vector3(-0.06, _driving_steer * 0.04, 0.0)
			p["spine2_rot"] = Vector3(-0.04, _driving_steer * 0.05, 0.0)
			p["neck_rot"] = Vector3(0.08, _driving_steer * 0.08, 0.0)
			p["head_rot"] = Vector3(0.06, _driving_steer * 0.14, 0.0)
			p["arm_l_rot"] = Vector3(-0.98 + _driving_steer * 0.22, 0.12, 0.05)
			p["arm_r_rot"] = Vector3(-0.98 - _driving_steer * 0.22, -0.12, -0.05)
			p["elbow_l_bend"] = 0.62
			p["elbow_r_bend"] = 0.62
			p["thigh_l_rot"] = Vector3(-1.28, 0.0, 0.06)
			p["thigh_r_rot"] = Vector3(-1.22, 0.0, -0.06)
			p["knee_l_bend"] = 1.22
			p["knee_r_bend"] = 1.16

		"slide":
			p["hips_offset"] = Vector3(0.0, -0.36 * _char_height_scale, 0.0)
			p["hips_rot"] = Vector3(-0.55, 0.18, 0.14 + turn_bank * 0.4)
			p["spine_rot"] = Vector3(-0.12, -0.10, -0.06)
			p["spine1_rot"] = Vector3(-0.10, -0.08, -0.04)
			p["spine2_rot"] = Vector3(-0.08, -0.06, -0.04)
			p["neck_rot"] = Vector3(0.32, 0.04, 0.0)
			p["head_rot"] = Vector3(0.34, -0.08 + look_yaw * 0.5, -0.06)
			p["arm_l_rot"] = Vector3(-0.45, 0.15, 0.35)
			p["arm_r_rot"] = Vector3(0.55, -0.15, -0.40)
			p["elbow_l_bend"] = 0.75
			p["elbow_r_bend"] = 0.55
			p["thigh_l_rot"] = Vector3(-1.05, 0.0, 0.06)
			p["knee_l_bend"] = 0.28
			p["foot_l_rot"] = Vector3(-0.22, 0.0, 0.0)
			p["thigh_r_rot"] = Vector3(0.35, 0.0, -0.12)
			p["knee_r_bend"] = 1.15
			p["foot_r_rot"] = Vector3(0.35, 0.0, 0.0)

		"land_roll":
			var arc: float = sin(_roll_progress * PI)
			p["hips_offset"] = Vector3(0.0, -0.22 * arc * _char_height_scale, 0.0)
			p["spine_rot"] = Vector3(0.22 * arc, 0.0, 0.0)
			p["spine1_rot"] = Vector3(0.22 * arc, 0.0, 0.0)
			p["spine2_rot"] = Vector3(0.20 * arc, 0.0, 0.0)
			p["neck_rot"] = Vector3(0.25 * arc, 0.0, 0.0)
			p["head_rot"] = Vector3(0.25 * arc, 0.0, 0.0)
			p["arm_l_rot"] = Vector3(-0.95 * arc, 0.0, 0.15 * arc)
			p["arm_r_rot"] = Vector3(-0.95 * arc, 0.0, -0.15 * arc)
			p["elbow_l_bend"] = 0.30 + 1.35 * arc
			p["elbow_r_bend"] = 0.30 + 1.35 * arc
			p["thigh_l_rot"] = Vector3(-1.15 * arc, 0.0, 0.0)
			p["thigh_r_rot"] = Vector3(-1.05 * arc, 0.0, 0.0)
			p["knee_l_bend"] = 1.55 * arc
			p["knee_r_bend"] = 1.45 * arc

	return p


# =============================================================================
# Virtual Anatomical FK Solver (Character-Root Space -> Godot Parent-Local Pose)
# =============================================================================
func _solve_and_apply_fk(pose: Dictionary, blend_alpha: float, snap_immediately: bool, ground_clamp_feet: bool) -> void:
	# Maps bone_idx -> solved character-root-space Transform3D
	var c_pose: Dictionary = {}
	# Maps bone_idx -> cumulative character-root-space delta rotation Quaternion
	var q_accum: Dictionary = {}
	var driven_order: Array[int] = []

	var hips_idx: int = _bones.get("hips", -1)
	if hips_idx < 0:
		return

	# 1. Pelvis / Root
	var q_hips: Quaternion = Quaternion.from_euler(pose["hips_rot"] as Vector3).normalized()
	var hips_rest: Transform3D = _crest[hips_idx]
	var hips_pos: Vector3 = hips_rest.origin + (pose["hips_offset"] as Vector3)
	c_pose[hips_idx] = Transform3D(Basis(q_hips) * hips_rest.basis, hips_pos)
	q_accum[hips_idx] = q_hips
	driven_order.append(hips_idx)

	# 2. Spine -> Neck -> Head chain
	var spine_parent: int = hips_idx
	var spine_keys: Array = [
		["spine", pose["spine_rot"]],
		["spine1", pose["spine1_rot"]],
		["spine2", pose["spine2_rot"]],
		["neck", pose["neck_rot"]],
		["head", pose["head_rot"]],
	]
	for item: Array in spine_keys:
		var b_idx: int = _bones.get(String(item[0]), -1)
		if b_idx < 0 or b_idx == spine_parent or not c_pose.has(spine_parent):
			continue
		var q_local: Quaternion = Quaternion.from_euler(item[1] as Vector3).normalized()
		var q_cur: Quaternion = ((q_accum[spine_parent] as Quaternion) * q_local).normalized()
		_solve_fk_child(b_idx, spine_parent, q_cur, c_pose, q_accum, driven_order)
		spine_parent = b_idx

	# 3. Left & Right Arm chains (with dynamic Q_down rest-to-hanging calibration!)
	var chest_idx: int = _bones.get("spine2", _bones.get("spine1", _bones.get("spine", hips_idx)))
	if not c_pose.has(chest_idx):
		chest_idx = hips_idx
	_solve_arm_chain("l", chest_idx, _arm_prox_l, _arm_dist_l, _q_down_l, _q_fore_down_l, pose, c_pose, q_accum, driven_order)
	_solve_arm_chain("r", chest_idx, _arm_prox_r, _arm_dist_r, _q_down_r, _q_fore_down_r, pose, c_pose, q_accum, driven_order)

	# 4. Left & Right Leg chains
	_solve_leg_chain("l", hips_idx, _thigh_prox_l, _thigh_dist_l, pose, c_pose, q_accum, driven_order)
	_solve_leg_chain("r", hips_idx, _thigh_prox_r, _thigh_dist_r, pose, c_pose, q_accum, driven_order)

	# 5. Subtle stance-foot ground clamp (prevents foot penetration / floating during Walk/Idle/Talk)
	if ground_clamp_feet:
		var fl: int = _bones.get("foot_l", -1)
		var fr: int = _bones.get("foot_r", -1)
		if fl >= 0 and fr >= 0 and c_pose.has(fl) and c_pose.has(fr):
			var lowest_foot_y: float = minf((c_pose[fl] as Transform3D).origin.y, (c_pose[fr] as Transform3D).origin.y)
			var y_corr: float = clampf(_rest_foot_y - lowest_foot_y, -0.045, 0.085)
			if absf(y_corr) > 0.0005:
				for b_idx: int in driven_order:
					var xf: Transform3D = c_pose[b_idx]
					xf.origin.y += y_corr
					c_pose[b_idx] = xf

	# 6. Exponential smoothing in character-root space & transform back to Skeleton3D space
	var final_s_pose: Dictionary = {}
	for b_idx: int in driven_order:
		var target_xf: Transform3D = c_pose[b_idx]
		var target_pos: Vector3 = target_xf.origin
		var target_scale: Vector3 = target_xf.basis.get_scale()
		var target_q: Quaternion = target_xf.basis.orthonormalized().get_rotation_quaternion().normalized()
		if snap_immediately or not _smoothed_pos.has(b_idx):
			_smoothed_pos[b_idx] = target_pos
			_smoothed_rot[b_idx] = target_q
		else:
			_smoothed_pos[b_idx] = (_smoothed_pos[b_idx] as Vector3).lerp(target_pos, blend_alpha)
			_smoothed_rot[b_idx] = (_smoothed_rot[b_idx] as Quaternion).slerp(target_q, blend_alpha).normalized()
		var sm_char_xf := Transform3D(Basis(_smoothed_rot[b_idx] as Quaternion).scaled(target_scale), _smoothed_pos[b_idx] as Vector3)
		final_s_pose[b_idx] = _char_to_skel * sm_char_xf

	# 7. Write exact Godot parent-local pose position & rotation in Godot-parent topological order
	var written: Dictionary = {}
	var remaining: Array[int] = driven_order.duplicate()
	var max_passes: int = remaining.size() + 2
	var pass_i: int = 0
	while not remaining.is_empty() and pass_i < max_passes:
		pass_i += 1
		var next_rem: Array[int] = []
		for b_idx: int in remaining:
			var gp_idx: int = _skeleton.get_bone_parent(b_idx)
			if gp_idx >= 0 and final_s_pose.has(gp_idx) and not written.has(gp_idx):
				next_rem.append(b_idx)
				continue
			var target_global: Transform3D = final_s_pose[b_idx]
			var local_xf: Transform3D
			if gp_idx < 0:
				local_xf = target_global
			else:
				var parent_global: Transform3D = final_s_pose[gp_idx] if final_s_pose.has(gp_idx) else _skeleton.get_bone_global_pose(gp_idx)
				local_xf = parent_global.affine_inverse() * target_global
			_skeleton.set_bone_pose_position(b_idx, local_xf.origin)
			_skeleton.set_bone_pose_rotation(b_idx, local_xf.basis.orthonormalized().get_rotation_quaternion().normalized())
			written[b_idx] = true
		remaining = next_rem

	# 8. Relaxed / Fist finger curl on finger child bones (parented under hand.l / hand.r)
	var target_curl_l: float = float(pose.get("finger_curl_l", 0.26))
	var target_curl_r: float = float(pose.get("finger_curl_r", 0.26))
	if snap_immediately:
		_smoothed_finger_curl_l = target_curl_l
		_smoothed_finger_curl_r = target_curl_r
	else:
		_smoothed_finger_curl_l = lerpf(_smoothed_finger_curl_l, target_curl_l, blend_alpha)
		_smoothed_finger_curl_r = lerpf(_smoothed_finger_curl_r, target_curl_r, blend_alpha)
	_apply_finger_curl(_finger_bones_l, _smoothed_finger_curl_l)
	_apply_finger_curl(_finger_bones_r, _smoothed_finger_curl_r)


func _solve_arm_chain(
	side: String,
	chest_idx: int,
	arm_prox_idx: int,
	arm_dist_idx: int,
	q_down: Quaternion,
	q_fore_down: Quaternion,
	pose: Dictionary,
	c_pose: Dictionary,
	q_accum: Dictionary,
	driven_order: Array[int]
) -> void:
	if not c_pose.has(chest_idx):
		return
	var q_chest: Quaternion = q_accum[chest_idx]

	var sh_idx: int = _bones.get("shoulder_" + side, -1)
	var arm_parent_idx: int = chest_idx
	var q_sh: Quaternion = q_chest
	if sh_idx >= 0:
		var q_sh_local: Quaternion = Quaternion.from_euler(pose["shoulder_" + side + "_rot"] as Vector3).normalized()
		q_sh = (q_chest * q_sh_local).normalized()
		_solve_fk_child(sh_idx, chest_idx, q_sh, c_pose, q_accum, driven_order)
		arm_parent_idx = sh_idx

	var q_arm_swing: Quaternion = Quaternion.from_euler(pose["arm_" + side + "_rot"] as Vector3).normalized()
	var q_upper_body: Quaternion = (q_chest * q_arm_swing).normalized()
	var q_upper_full: Quaternion = (q_upper_body * q_down).normalized()

	var fore_parent_idx: int = arm_parent_idx
	if arm_prox_idx >= 0:
		_solve_fk_child(arm_prox_idx, arm_parent_idx, q_upper_full, c_pose, q_accum, driven_order)
		fore_parent_idx = arm_prox_idx
	if arm_dist_idx >= 0 and arm_dist_idx != arm_prox_idx:
		_solve_fk_child(arm_dist_idx, fore_parent_idx, q_upper_full, c_pose, q_accum, driven_order)

	var elbow_bend: float = maxf(0.0, float(pose["elbow_" + side + "_bend"]))
	var fore_twist: float = float(pose["forearm_" + side + "_twist"])
	var fore_tw_idx: int = _bones.get("forearm_twist_" + side, -1)
	var has_twist_bone: bool = (fore_tw_idx >= 0 and fore_tw_idx != _bones.get("forearm_" + side, -1))
	# Distribute pronation smoothly (40% proximal forearm, 100% distal forearm_twist & hand)
	var prox_twist: float = fore_twist * 0.40 if has_twist_bone else fore_twist
	var q_elbow_prox: Quaternion = (Quaternion(Vector3.RIGHT, -elbow_bend) * Quaternion(Vector3.UP, prox_twist)).normalized()
	var q_elbow_dist: Quaternion = (Quaternion(Vector3.RIGHT, -elbow_bend) * Quaternion(Vector3.UP, fore_twist)).normalized()
	var q_fore_prox_body: Quaternion = (q_upper_body * q_elbow_prox).normalized()
	var q_fore_dist_body: Quaternion = (q_upper_body * q_elbow_dist).normalized()
	var q_fore_prox_full: Quaternion = (q_fore_prox_body * q_fore_down).normalized()
	var q_fore_dist_full: Quaternion = (q_fore_dist_body * q_fore_down).normalized()

	var fore_idx: int = _bones.get("forearm_" + side, -1)
	var hand_parent_idx: int = fore_parent_idx
	if fore_idx >= 0:
		_solve_fk_child(fore_idx, fore_parent_idx, q_fore_prox_full, c_pose, q_accum, driven_order)
		hand_parent_idx = fore_idx

	if has_twist_bone and hand_parent_idx >= 0:
		_solve_fk_child(fore_tw_idx, hand_parent_idx, q_fore_dist_full, c_pose, q_accum, driven_order)

	var hand_idx: int = _bones.get("hand_" + side, -1)
	if hand_idx >= 0 and hand_parent_idx >= 0:
		var q_hand_local: Quaternion = Quaternion.from_euler(pose["hand_" + side + "_rot"] as Vector3).normalized()
		var q_hand_full: Quaternion = (q_fore_dist_body * q_hand_local * q_fore_down).normalized()
		_solve_fk_child(hand_idx, hand_parent_idx, q_hand_full, c_pose, q_accum, driven_order)


func _solve_leg_chain(
	side: String,
	hips_idx: int,
	thigh_prox_idx: int,
	thigh_dist_idx: int,
	pose: Dictionary,
	c_pose: Dictionary,
	q_accum: Dictionary,
	driven_order: Array[int]
) -> void:
	if not c_pose.has(hips_idx):
		return
	var q_hips: Quaternion = q_accum[hips_idx]

	var q_thigh_local: Quaternion = Quaternion.from_euler(pose["thigh_" + side + "_rot"] as Vector3).normalized()
	var q_thigh: Quaternion = (q_hips * q_thigh_local).normalized()
	var leg_parent_idx: int = hips_idx
	if thigh_prox_idx >= 0:
		_solve_fk_child(thigh_prox_idx, hips_idx, q_thigh, c_pose, q_accum, driven_order)
		leg_parent_idx = thigh_prox_idx
	if thigh_dist_idx >= 0 and thigh_dist_idx != thigh_prox_idx:
		_solve_fk_child(thigh_dist_idx, leg_parent_idx, q_thigh, c_pose, q_accum, driven_order)

	var knee_bend: float = maxf(0.0, float(pose["knee_" + side + "_bend"]))
	var q_leg: Quaternion = (q_thigh * Quaternion(Vector3.RIGHT, knee_bend)).normalized()
	var leg_idx: int = _bones.get("leg_" + side, -1)
	var foot_parent_idx: int = leg_parent_idx
	if leg_idx >= 0:
		_solve_fk_child(leg_idx, leg_parent_idx, q_leg, c_pose, q_accum, driven_order)
		foot_parent_idx = leg_idx

	var leg_tw_idx: int = _bones.get("leg_twist_" + side, -1)
	if leg_tw_idx >= 0 and leg_tw_idx != leg_idx and foot_parent_idx >= 0:
		_solve_fk_child(leg_tw_idx, foot_parent_idx, q_leg, c_pose, q_accum, driven_order)

	var foot_idx: int = _bones.get("foot_" + side, -1)
	var toe_parent_idx: int = foot_parent_idx
	var q_foot: Quaternion = q_leg
	if foot_idx >= 0 and foot_parent_idx >= 0:
		var q_foot_local: Quaternion = Quaternion.from_euler(pose["foot_" + side + "_rot"] as Vector3).normalized()
		q_foot = (q_leg * q_foot_local).normalized()
		_solve_fk_child(foot_idx, foot_parent_idx, q_foot, c_pose, q_accum, driven_order)
		toe_parent_idx = foot_idx

	var toe_idx: int = _bones.get("toe_" + side, -1)
	if toe_idx >= 0 and toe_parent_idx >= 0:
		var q_toe_local: Quaternion = Quaternion.from_euler(pose["toe_" + side + "_rot"] as Vector3).normalized()
		var q_toe: Quaternion = (q_foot * q_toe_local).normalized()
		_solve_fk_child(toe_idx, toe_parent_idx, q_toe, c_pose, q_accum, driven_order)


func _solve_fk_child(
	bone_idx: int,
	parent_idx: int,
	q_cur: Quaternion,
	c_pose: Dictionary,
	q_accum: Dictionary,
	driven_order: Array[int]
) -> void:
	var p_rest: Transform3D = _crest[parent_idx]
	var b_rest: Transform3D = _crest[bone_idx]
	var p_pose: Transform3D = c_pose[parent_idx]
	var q_parent: Quaternion = q_accum[parent_idx]
	var rest_offset: Vector3 = b_rest.origin - p_rest.origin
	var new_origin: Vector3 = p_pose.origin + (q_parent * rest_offset)
	c_pose[bone_idx] = Transform3D(Basis(q_cur) * b_rest.basis, new_origin)
	q_accum[bone_idx] = q_cur
	driven_order.append(bone_idx)


func _apply_finger_curl(finger_indices: Array[int], curl_amount: float) -> void:
	# Maps curl_amount in [0, 1] -> natural human finger curve:
	#   idle (~0.46) -> 18-32 deg inward curl per phalanx with index->pinky cascade
	#   punch (~0.95) -> tight 60-78 deg closed fist
	var base_rad: float = clampf(curl_amount, 0.0, 1.0) * 1.22
	for f_idx: int in finger_indices:
		var bname: String = _skeleton.get_bone_name(f_idx).to_lower()
		if bname.contains("base") or bname.contains("metacarpal"):
			continue
		var curl_sign: float = float(_finger_curl_sign.get(f_idx, -1.0))
		var phalanx_scale: float = 0.78
		if bname.contains("thumb"):
			# Relaxed thumb opposition & subtle distal ease
			if bname.contains("1"):
				phalanx_scale = 0.56
			elif bname.contains("2"):
				phalanx_scale = 0.62
			else:
				phalanx_scale = 0.50
		else:
			# Natural anatomical phalanx curve (middle phalanx curls deepest)
			if bname.contains("2"):
				phalanx_scale = 0.88
			elif bname.contains("3"):
				phalanx_scale = 0.78
			else:
				phalanx_scale = 0.68
			# Natural anatomical finger cascade: index slightly looser -> pinky slightly more curled
			if bname.contains("index"):
				phalanx_scale *= 0.85
			elif bname.contains("middle"):
				phalanx_scale *= 0.98
			elif bname.contains("ring"):
				phalanx_scale *= 1.08
			elif bname.contains("pinky"):
				phalanx_scale *= 1.16

		var rest_q: Quaternion = _finger_rest_q.get(f_idx, Quaternion.IDENTITY)
		var bend_q: Quaternion = Quaternion(Vector3.RIGHT, curl_sign * base_rad * phalanx_scale)
		_skeleton.set_bone_pose_rotation(f_idx, (rest_q * bend_q).normalized())


# =============================================================================
# Helpers
# =============================================================================
func _is_finger_bone_name(low_name: String) -> bool:
	return (
		low_name.contains("index")
		or low_name.contains("middle")
		or low_name.contains("ring")
		or low_name.contains("pinky")
		or low_name.contains("thumb")
		or low_name.contains("f_index")
		or low_name.contains("f_middle")
		or low_name.contains("f_ring")
		or low_name.contains("f_pinky")
	)


func _is_left_bone(low_name: String) -> bool:
	return (
		low_name.ends_with(".l")
		or low_name.contains(".l_")
		or low_name.contains(".l.")
		or low_name.ends_with("_l")
		or low_name.contains("left")
	)


func _is_right_bone(low_name: String) -> bool:
	return (
		low_name.ends_with(".r")
		or low_name.contains(".r_")
		or low_name.contains(".r.")
		or low_name.ends_with("_r")
		or low_name.contains("right")
	)


func _normalize_state(raw: String) -> String:
	var s: String = raw.to_lower().strip_edges()
	if s == "sprint":
		return "run"
	if s == "talking" or s == "conversation" or s == "dialogue":
		return "talk"
	if s.is_empty():
		return "idle"
	return s


func _get_punch_duration(clip_name: StringName) -> float:
	return 0.56 if clip_name == &"punch_right" else 0.48


func _compute_punch_blend_weight() -> float:
	if not _punch_active or _punch_clip == &"":
		return 0.0
	var clip_len: float = _get_punch_duration(_punch_clip)
	var w_in: float = clampf(_punch_time / PUNCH_BLEND_IN, 0.0, 1.0)
	var w_out: float = clampf((clip_len - _punch_time) / PUNCH_BLEND_OUT, 0.0, 1.0)
	var raw_w: float = minf(w_in, w_out)
	return raw_w * raw_w * (3.0 - 2.0 * raw_w)


func _compute_ground_loco_weights(state: String, speed: float, walk_speed: float, sprint_speed: float) -> Vector4:
	var walk_ref: float = clampf(walk_speed, 1.4, 2.5)
	var jog_ref: float = JOG_REF_SPEED
	var run_ref: float = maxf(sprint_speed, 5.4)

	var eff_speed: float = maxf(speed, 0.0)
	if state == "idle" and eff_speed < 0.06:
		return Vector4(1.0, 0.0, 0.0, 0.0)
	if state == "run" and eff_speed < jog_ref:
		eff_speed = maxf(eff_speed, jog_ref)

	var w_idle: float = 0.0
	var w_walk: float = 0.0
	var w_jog: float = 0.0
	var w_run: float = 0.0

	if eff_speed <= 0.06:
		w_idle = 1.0
	elif eff_speed < walk_ref:
		var t: float = smoothstep(0.06, walk_ref, eff_speed)
		w_idle = 1.0 - t
		w_walk = t
	elif eff_speed < jog_ref:
		var t: float = smoothstep(walk_ref, jog_ref, eff_speed)
		w_walk = 1.0 - t
		w_jog = t
	elif eff_speed < run_ref:
		var t: float = smoothstep(jog_ref, run_ref, eff_speed)
		w_jog = 1.0 - t
		w_run = t
	else:
		w_run = 1.0

	var total: float = w_idle + w_walk + w_jog + w_run
	if total > 0.0001:
		return Vector4(w_idle / total, w_walk / total, w_jog / total, w_run / total)
	return Vector4(1.0, 0.0, 0.0, 0.0)
