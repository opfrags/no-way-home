class_name V5AnimationDriver
extends Node3D
## =============================================================================
## No Way Home (V5) — Freya GTA-5 Locomotion, Punch Combat & Hair Physics Driver
## -----------------------------------------------------------------------------
## Drives Freya.glb (175-bone Rigify DEF-* Skeleton3D at Unity_Rig/Skeleton3D):
##   1. Unified 7-clip 54-track AnimationLibrary
##      (res://assets/animations/freya_locomotion_lib.tres):
##      idle (2.00s), walk (1.05s), jog (0.72s), run (0.54s), jump (0.75s),
##      punch_left (0.48s), punch_right (0.56s) — pure quaternion-interpolated
##      full-body blending across all 53 rotation tracks (including fingers)
##      + DEF-spine root position track.
##   2. GTA-5 continuous speed-blended locomotion:
##      Idle (0.0 m/s) -> Walk (2.1 m/s) -> Jog (4.0 m/s) -> Run (6.2 m/s)
##      with ~0.22s exponential smoothing, synchronized normalized stride phase
##      (zero Walk->Jog->Run snaps), subtle turn banking (±6° max), and subtle
##      camera head-look (±15° max).
##   3. Punch combat overlay (trigger_punch / is_punching):
##      Alternates punch_left (jab) -> punch_right (cross) with crisp 0.08s
##      blend-in, 0.16s blend-out, 0.65s combo window, and dynamic hair whip!
##   4. Real-time damped 3D spring-mass hair physics on Freya's Hair mesh
##      (ShaderMaterial preserving her exact original textures & alpha prepass).
## =============================================================================

signal character_loaded(character_id: String, display_name: String, rig_mode: String)
signal punch_triggered(punch_clip: String)

const PROTAGONIST_GLB_PATH := "res://assets/characters/protagonist_streetwear.glb"
const ARP_ANIMATOR_SCRIPT_PATH := "res://scripts/v5/v5_arp_character_animator.gd"
const FREYA_GLB_PATH := "res://private_content/Freya.glb"
const FREYA_ASSET_GLB_PATH := "res://assets/characters/Freya.glb"
const FREYA_LOCO_LIB_PATH := "res://assets/animations/freya_locomotion_lib.tres"
const REQUIRED_CLIP_NAMES: Array[StringName] = [
	&"idle",
	&"walk",
	&"jog",
	&"run",
	&"jump",
	&"punch_left",
	&"punch_right",
]

# GTA-5 locomotion speed anchors (m/s) and smooth ~0.22s exponential time constants
const WALK_REF_SPEED := 2.1
const JOG_REF_SPEED := 4.0
const RUN_REF_SPEED := 6.2
const SPEED_SMOOTH_TAU := 0.073    # 3*tau ~= 0.22s smooth transition
const GROUND_POSE_TAU := 0.073     # ~0.22s exponential pose smoothing
const JUMP_POSE_TAU := 0.045
const PUNCH_POSE_TAU := 0.024

# Subtle non-destructive layering limits (radians)
const MAX_TURN_BANK_RAD := 0.10472   # ±6 degrees max pelvis/torso roll
const MAX_HEAD_LOOK_RAD := 0.26180   # ±15 degrees max neck/head yaw

# Punch combat timings
const PUNCH_BLEND_IN := 0.08
const PUNCH_BLEND_OUT := 0.16
const PUNCH_COMBO_WINDOW := 0.65
const PUNCH_CHAIN_THRESHOLD := 0.62

## Playable character roster: Main Protagonist (Streetwear ARP rig) default + V9 Freya.
const CHARACTER_ROSTER: Array[Dictionary] = [
	{
		"id": "protagonist",
		"display_name": "Protagonist (Streetwear)",
		"paths": [
			"res://assets/characters/protagonist_streetwear.glb",
			"res://private_content/protagonist_streetwear.glb",
		],
		"sole_offset_y": 0.0,
		"height": 1.80,
		"use_freya_lib": false,
		"use_hair_shader": false,
	},
	{
		"id": "freya",
		"display_name": "Freya",
		"paths": [
			"res://private_content/Freya.glb",
			"res://private_content/Freya.gltf",
			"res://assets/characters/Freya.glb",
		],
		"sole_offset_y": 0.0008,
		"height": 1.72,
		"use_freya_lib": true,
		"use_hair_shader": true,
	},
]

## Auto-Rig Pro (ARP) 68-deform-bone skeleton exact alias map for protagonist_streetwear.glb.
const ARP_BONE_ALIASES: Dictionary = {
	"hips": "root.x",
	"spine": "spine_01.x",
	"spine1": "spine_02.x",
	"spine2": "spine_03.x",
	"neck": "neck.x",
	"head": "head.x",
	"shoulder_l": "shoulder.l",
	"arm_l": "arm_stretch.l",
	"forearm_l": "forearm_stretch.l",
	"forearm_twist_l": "forearm_twist.l",
	"hand_l": "hand.l",
	"shoulder_r": "shoulder.r",
	"arm_r": "arm_stretch.r",
	"forearm_r": "forearm_stretch.r",
	"forearm_twist_r": "forearm_twist.r",
	"hand_r": "hand.r",
	"upleg_l": "thigh_stretch.l",
	"thigh_twist_l": "thigh_twist.l",
	"leg_l": "leg_stretch.l",
	"foot_l": "foot.l",
	"toe_l": "toes_01.l",
	"upleg_r": "thigh_stretch.r",
	"thigh_twist_r": "thigh_twist.r",
	"leg_r": "leg_stretch.r",
	"foot_r": "foot.r",
	"toe_r": "toes_01.r",
}

## Verified Freya Rigify DEF-*, Auto-Rig Pro (*.x/*.l/*.r), and Mixamo/humanoid bone candidates.
const BONE_CANDIDATES: Dictionary = {
	"hips": ["DEF-spine", "root.x", "Hips", "mixamorig:Hips", "pelvis", "Pelvis"],
	"spine": ["DEF-spine.001", "spine_01.x", "Spine", "mixamorig:Spine", "spine_01"],
	"spine1": ["DEF-spine.002", "spine_02.x", "Spine1", "mixamorig:Spine1", "spine_02"],
	"spine2": ["DEF-spine.003", "spine_03.x", "Spine2", "mixamorig:Spine2", "spine_03", "Chest"],
	"neck": ["DEF-spine.004", "neck.x", "Neck", "mixamorig:Neck", "neck_01"],
	"neck1": ["DEF-spine.005"],
	"head": ["DEF-spine.006", "head.x", "Head", "mixamorig:Head", "head"],
	"shoulder_l": ["DEF-shoulder.L", "shoulder.l", "LeftShoulder", "mixamorig:LeftShoulder", "clavicle_l"],
	"arm_l": ["DEF-upper_arm.L", "arm_stretch.l", "LeftArm", "mixamorig:LeftArm", "upperarm_l"],
	"forearm_l": ["DEF-forearm.L", "forearm_stretch.l", "LeftForeArm", "mixamorig:LeftForeArm", "lowerarm_l"],
	"forearm_twist_l": ["forearm_twist.l"],
	"hand_l": ["DEF-hand.L", "hand.l", "LeftHand", "mixamorig:LeftHand", "hand_l"],
	"shoulder_r": ["DEF-shoulder.R", "shoulder.r", "RightShoulder", "mixamorig:RightShoulder", "clavicle_r"],
	"arm_r": ["DEF-upper_arm.R", "arm_stretch.r", "RightArm", "mixamorig:RightArm", "upperarm_r"],
	"forearm_r": ["DEF-forearm.R", "forearm_stretch.r", "RightForeArm", "mixamorig:RightForeArm", "lowerarm_r"],
	"forearm_twist_r": ["forearm_twist.r"],
	"hand_r": ["DEF-hand.R", "hand.r", "RightHand", "mixamorig:RightHand", "hand_r"],
	"upleg_l": ["DEF-thigh.L", "thigh_stretch.l", "LeftUpLeg", "mixamorig:LeftUpLeg", "thigh_l"],
	"thigh_twist_l": ["thigh_twist.l"],
	"leg_l": ["DEF-shin.L", "leg_stretch.l", "LeftLeg", "mixamorig:LeftLeg", "calf_l"],
	"foot_l": ["DEF-foot.L", "foot.l", "LeftFoot", "mixamorig:LeftFoot", "foot_l"],
	"toe_l": ["DEF-toe.L", "toes_01.l", "LeftToeBase", "mixamorig:LeftToeBase", "ball_l"],
	"upleg_r": ["DEF-thigh.R", "thigh_stretch.r", "RightUpLeg", "mixamorig:RightUpLeg", "thigh_r"],
	"thigh_twist_r": ["thigh_twist.r"],
	"leg_r": ["DEF-shin.R", "leg_stretch.r", "RightLeg", "mixamorig:RightLeg", "calf_r"],
	"foot_r": ["DEF-foot.R", "foot.r", "RightFoot", "mixamorig:RightFoot", "foot_r"],
	"toe_r": ["DEF-toe.R", "toes_01.r", "RightToeBase", "mixamorig:RightToeBase", "ball_r"],
}

## Real-time GPU hair physics shader (preserves Freya's original albedo/normal/alpha).
const HAIR_PHYSICS_SHADER_CODE := """
shader_type spatial;
render_mode depth_prepass_alpha, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D u_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D u_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool u_has_albedo_tex = true;
uniform bool u_has_normal_tex = true;
uniform vec4 u_albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float u_roughness : hint_range(0.0, 1.0) = 0.72;
uniform float u_specular : hint_range(0.0, 1.0) = 0.22;
uniform float u_alpha_scissor : hint_range(0.0, 1.0) = 0.35;

uniform float u_head_root_y = 1.71;
uniform float u_hair_len = 0.688;
uniform vec3 u_hair_offset = vec3(0.0, 0.0, 0.0);
uniform vec3 u_hair_sway = vec3(0.0, 0.0, 0.0);
uniform float u_wind_time = 0.0;
uniform float u_motion_energy = 0.0;

void vertex() {
	float w_lin = clamp((u_head_root_y - VERTEX.y) / max(u_hair_len, 0.1), 0.0, 1.0);
	float weight = w_lin * w_lin;
	float tip_weight = weight * w_lin;

	// Harare Highveld ambient breeze + stride/punch strand flutter
	float phase_a = u_wind_time * 2.35 + VERTEX.x * 9.0 + VERTEX.y * 5.2;
	float phase_b = u_wind_time * 3.80 + VERTEX.z * 10.5 - VERTEX.y * 6.5;
	float breeze_amp = 0.0085 + 0.015 * u_motion_energy;
	vec3 breeze = vec3(
		sin(phase_a) * breeze_amp + cos(phase_b * 0.7) * breeze_amp * 0.45,
		sin(phase_b) * breeze_amp * 0.25,
		cos(phase_a * 0.85) * breeze_amp * 0.70
	);

	vec3 disp = u_hair_offset * weight + u_hair_sway * tip_weight + breeze * weight;

	// Subtle aerodynamic lift & arc-length preservation when flowing backward
	float horiz_len = length(disp.xz);
	disp.y += horiz_len * 0.24 * w_lin;

	// Prevent hair strands from collapsing forward into the torso/chest
	if (VERTEX.z < 0.02) {
		disp.z -= horiz_len * 0.08 * weight;
	}

	VERTEX += disp;
}

void fragment() {
	vec4 alb = u_albedo_color;
	if (u_has_albedo_tex) {
		alb *= texture(u_albedo_tex, UV);
	}
	ALBEDO = alb.rgb;
	ALPHA = alb.a;
	ALPHA_SCISSOR_THRESHOLD = u_alpha_scissor;
	ROUGHNESS = u_roughness;
	METALLIC = 0.0;
	SPECULAR = u_specular;
	if (u_has_normal_tex) {
		NORMAL_MAP = texture(u_normal_tex, UV).xyz;
		NORMAL_MAP_DEPTH = 0.85;
	}
}
"""


## FreyaClipLibrary loads res://assets/animations/freya_locomotion_lib.tres,
## registers all 7 clips onto Freya's AnimationPlayer, and indexes all 54
## tracks (53 rotation_3d + 1 DEF-spine position_3d) for direct zero-snap
## quaternion-interpolated full-body blending.
class FreyaClipLibrary extends RefCounted:
	var _player: AnimationPlayer = null
	var _lib_prefix: String = "freya/"
	var _clips: Dictionary = {}             # StringName -> Animation
	var _rot_tracks: Dictionary = {}        # StringName -> Dictionary(bone_idx -> track_idx)
	var _hips_pos_tracks: Dictionary = {}   # StringName -> int track_idx
	var _tracked_bones: Array[int] = []     # Sorted union of all animated bone indices
	var _max_track_count: int = 0

	func configure(
		player: AnimationPlayer,
		anim_lib: AnimationLibrary,
		model: Node3D,
		skeleton: Skeleton3D
	) -> bool:
		_player = null
		_clips.clear()
		_rot_tracks.clear()
		_hips_pos_tracks.clear()
		_tracked_bones.clear()
		_max_track_count = 0

		if not is_instance_valid(player) or anim_lib == null or not is_instance_valid(skeleton):
			return false

		var skel_rel_path: String = String(model.get_path_to(skeleton)) if is_instance_valid(model) else "Unity_Rig/Skeleton3D"
		var working_lib := AnimationLibrary.new()
		var bone_set: Dictionary = {}

		for clip_name: StringName in anim_lib.get_animation_list():
			var src_clip: Animation = anim_lib.get_animation(clip_name)
			if src_clip == null or src_clip.length <= 0.0:
				continue
			var clip: Animation = src_clip.duplicate() as Animation
			if clip == null:
				continue

			var rot_map: Dictionary = {}
			var hips_pos_idx: int = -1
			var track_count: int = clip.get_track_count()
			_max_track_count = maxi(_max_track_count, track_count)

			for t_idx: int in range(track_count):
				var tp: NodePath = clip.track_get_path(t_idx)
				if tp.get_subname_count() != 1:
					continue
				var bname: StringName = tp.get_subname(0)
				var bidx: int = skeleton.find_bone(bname)
				if bidx < 0:
					continue

				# Ensure AnimationPlayer track path resolves cleanly to Freya's Skeleton3D
				if is_instance_valid(model) and not skel_rel_path.is_empty():
					var target_node: Node = model.get_node_or_null(NodePath(tp.get_concatenated_names()))
					if target_node != skeleton:
						clip.track_set_path(t_idx, NodePath("%s:%s" % [skel_rel_path, String(bname)]))

				var ttype: Animation.TrackType = clip.track_get_type(t_idx)
				if ttype == Animation.TYPE_ROTATION_3D:
					rot_map[bidx] = t_idx
					bone_set[bidx] = true
				elif ttype == Animation.TYPE_POSITION_3D and String(bname) == "DEF-spine":
					hips_pos_idx = t_idx

			if rot_map.size() > 0:
				working_lib.add_animation(clip_name, clip)
				_clips[clip_name] = clip
				_rot_tracks[clip_name] = rot_map
				_hips_pos_tracks[clip_name] = hips_pos_idx

		# Require core locomotion clips
		if not _clips.has(&"idle") or not _clips.has(&"walk"):
			return false

		if player.has_animation_library(&"freya"):
			player.remove_animation_library(&"freya")
		player.add_animation_library(&"freya", working_lib)
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_player = player

		for bidx: int in bone_set.keys():
			_tracked_bones.append(bidx)
		_tracked_bones.sort()
		return _tracked_bones.size() > 0

	func is_configured() -> bool:
		return is_instance_valid(_player) and _clips.size() > 0 and _tracked_bones.size() > 0

	func has_clip(clip_name: StringName) -> bool:
		return _clips.has(clip_name)

	func get_clip_count() -> int:
		return _clips.size()

	func get_clip_names() -> Array[String]:
		var names: Array[String] = []
		for k: StringName in _clips.keys():
			names.append(String(k))
		names.sort()
		return names

	func get_tracked_bones() -> Array[int]:
		return _tracked_bones

	func get_track_count() -> int:
		return _max_track_count

	func get_clip_length(clip_name: StringName) -> float:
		var c: Animation = _clips.get(clip_name, null) as Animation
		return c.length if c != null else 1.0

	func sample_rot(clip_name: StringName, bone_idx: int, time_sec: float, fallback_q: Quaternion) -> Quaternion:
		var c: Animation = _clips.get(clip_name, null) as Animation
		if c == null:
			return fallback_q
		var rmap: Dictionary = _rot_tracks.get(clip_name, {})
		if not rmap.has(bone_idx):
			return fallback_q
		var t_idx: int = int(rmap[bone_idx])
		var clamped_t: float = fposmod(time_sec, c.length) if c.loop_mode != Animation.LOOP_NONE else clampf(time_sec, 0.0, c.length)
		return c.rotation_track_interpolate(t_idx, clamped_t).normalized()

	func sample_hips_pos(clip_name: StringName, time_sec: float, fallback_pos: Vector3) -> Vector3:
		var c: Animation = _clips.get(clip_name, null) as Animation
		if c == null:
			return fallback_pos
		var t_idx: int = int(_hips_pos_tracks.get(clip_name, -1))
		if t_idx < 0:
			return fallback_pos
		var clamped_t: float = fposmod(time_sec, c.length) if c.loop_mode != Animation.LOOP_NONE else clampf(time_sec, 0.0, c.length)
		return c.position_track_interpolate(t_idx, clamped_t)

	func sync_player_state(active_clip: StringName, time_sec: float) -> void:
		if not is_instance_valid(_player) or not _clips.has(active_clip):
			return
		var full_name: StringName = StringName(_lib_prefix + String(active_clip))
		if _player.current_animation != full_name:
			_player.play(full_name)
		var c: Animation = _clips[active_clip] as Animation
		var t: float = fposmod(time_sec, c.length) if c.loop_mode != Animation.LOOP_NONE else clampf(time_sec, 0.0, c.length)
		_player.seek(t, false)


@export var auto_load_on_ready: bool = true

var _available_ids: Array[String] = []
var _active_character_id: String = "protagonist"
var _active_display_name: String = "Protagonist (Streetwear)"
var _rig_mode: String = "arp_procedural"

var _visual_carrier: Node3D = null
var _model_root: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _clip_lib: FreyaClipLibrary = null
var _arp_animator: Node = null
var _base_carrier_y: float = -0.0008

# Resolved full-joint bone map & rest-space caches for ALL bones on Freya's Skeleton3D
var _bone_map: Dictionary = {}              # canonical_key -> int bone_idx
var _bone_rest_q: Dictionary = {}           # bone_idx -> Quaternion
var _bone_global_rest_q: Dictionary = {}    # bone_idx -> Quaternion
var _bone_rest_pos: Dictionary = {}         # bone_idx -> Vector3
var _bone_pose_cache: Dictionary = {}       # bone_idx -> Quaternion (smoothed output)
var _hips_pos_cache: Vector3 = Vector3.ZERO
var _skeleton_is_rigify: bool = true
var _skeleton_is_arp: bool = false
var _rest_arm_adduct_l: float = -0.56
var _rest_arm_adduct_r: float = 0.56
var _forearm_hinge_axis_l: Vector3 = Vector3.LEFT
var _forearm_hinge_axis_r: Vector3 = Vector3.LEFT

# Synchronized normalized locomotion phase & clip clocks
var _norm_stride_phase: float = 0.0  # [0.0, 1.0) shared across walk/jog/run
var _stride_phase: float = 0.0       # [0.0, TAU) mirror for hair bounce & special states
var _idle_time: float = 0.0
var _jump_time: float = 0.0
var _was_airborne: bool = false

# Punch combat overlay state (alternates punch_left -> punch_right)
var _punch_active: bool = false
var _punch_clip: StringName = &""
var _punch_time: float = 0.0
var _punch_next_is_right: bool = false
var _punch_combo_timer: float = 0.0

# Auxiliary V4/V5 state parameters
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

# GTA-5 continuous momentum, banking & head-look state
var _smoothed_speed: float = 0.0
var _prev_planar_speed: float = 0.0
var _smoothed_accel: float = 0.0
var _smoothed_turn_rate: float = 0.0
var _camera_look_yaw: float = 0.0
var _world_velocity_hint: Vector3 = Vector3.ZERO
var _has_world_velocity_hint: bool = false

# Real-time 3D damped spring-mass hair physics state
var _hair_mesh: MeshInstance3D = null
var _hair_shader_mat: ShaderMaterial = null
var _hair_root_y_rest: float = 1.71
var _hair_length: float = 0.688
var _hair_pos: Vector3 = Vector3.ZERO
var _hair_vel: Vector3 = Vector3.ZERO
var _hair_sway_pos: Vector3 = Vector3.ZERO
var _hair_sway_vel: Vector3 = Vector3.ZERO
var _hair_wind_time: float = 0.0
var _hair_motion_energy: float = 0.0

# Continuous _process() state backing (ensures Freya animates even without external tick)
var _current_state: String = "idle"
var _current_planar_speed: float = 0.0
var _current_vertical_velocity: float = 0.0
var _current_turn_rate: float = 0.0
var _current_walk_speed: float = WALK_REF_SPEED
var _current_sprint_speed: float = RUN_REF_SPEED
var _updated_this_frame: bool = false


func _ready() -> void:
	_scan_available_characters()
	if auto_load_on_ready:
		load_default_character()


## Drives smooth skeletal animation & hair physics every frame even when no
## external controller calls update_locomotion().
func _process(delta: float) -> void:
	if _updated_this_frame:
		_updated_this_frame = false
		return
	if is_instance_valid(_skeleton) and is_instance_valid(_visual_carrier):
		_step_skeletal_animation(
			delta,
			_current_state,
			_current_planar_speed,
			_current_vertical_velocity,
			_current_turn_rate,
			_current_walk_speed,
			_current_sprint_speed
		)


## Scans disk for Freya GLB availability.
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


func get_character_visual() -> Node3D:
	return _visual_carrier


func get_skeleton() -> Skeleton3D:
	return _skeleton


func get_animation_player() -> AnimationPlayer:
	return _anim_player


func get_hair_shader_material() -> ShaderMaterial:
	return _hair_shader_mat


func get_hair_physics_state() -> Dictionary:
	return {
		"has_hair_shader": _hair_shader_mat != null,
		"hair_offset": _hair_pos,
		"hair_sway": _hair_sway_pos,
		"wind_time": _hair_wind_time,
		"motion_energy": _hair_motion_energy,
		"root_y": _hair_root_y_rest,
		"hair_len": _hair_length,
	}


func get_locomotion_library_status() -> Dictionary:
	return {
		"configured": _clip_lib != null and _clip_lib.is_configured(),
		"rig_mode": _rig_mode,
		"clip_count": _clip_lib.get_clip_count() if _clip_lib != null else 0,
		"clips": _clip_lib.get_clip_names() if _clip_lib != null else [],
		"track_count": _clip_lib.get_track_count() if _clip_lib != null else 0,
		"tracked_bones": _clip_lib.get_tracked_bones().size() if _clip_lib != null else 0,
		"smoothed_speed": _smoothed_speed,
		"smoothed_turn_rate": _smoothed_turn_rate,
		"is_punching": _punch_active,
		"active_punch_clip": String(_punch_clip),
	}


## Backwards-compatible status alias.
func get_rokoko_status() -> Dictionary:
	var st: Dictionary = get_locomotion_library_status()
	st["idle_tracks"] = _clip_lib.get_tracked_bones().size() if _clip_lib != null else 0
	st["walk_tracks"] = _clip_lib.get_tracked_bones().size() if _clip_lib != null else 0
	st["smoothed_accel"] = _smoothed_accel
	return st


# -----------------------------------------------------------------------------
# Punch Combat API
# -----------------------------------------------------------------------------
## Triggers an alternating left jab (punch_left, 0.48s) -> right cross
## (punch_right, 0.56s) with crisp 0.08s blend-in, 0.16s blend-out, and a
## dynamic hair whip impulse matching her torso twist.
## Returns the triggered clip name ("punch_left" or "punch_right"), or "" if
## blocked mid-windup.
func _get_punch_duration(clip_name: StringName) -> float:
	if _clip_lib != null and _clip_lib.is_configured() and _clip_lib.has_clip(clip_name):
		return _clip_lib.get_clip_length(clip_name)
	return 0.56 if clip_name == &"punch_right" else 0.48


func trigger_punch(force_clip: String = "") -> String:
	var has_lib: bool = _clip_lib != null and _clip_lib.is_configured()
	if not has_lib and not is_instance_valid(_skeleton):
		return ""

	if _punch_active and force_clip.is_empty():
		var cur_len: float = _get_punch_duration(_punch_clip)
		if _punch_time < cur_len * PUNCH_CHAIN_THRESHOLD:
			return ""

	var chosen: StringName
	if not force_clip.is_empty():
		var fc := StringName(force_clip.to_lower().strip_edges())
		if (has_lib and _clip_lib.has_clip(fc)) or (not has_lib and (fc == &"punch_left" or fc == &"punch_right")):
			chosen = fc
		else:
			chosen = &"punch_left"
	else:
		var use_right: bool = _punch_next_is_right and (_punch_combo_timer > 0.0 or _punch_active)
		var can_right: bool = (not has_lib) or _clip_lib.has_clip(&"punch_right")
		chosen = &"punch_right" if (use_right and can_right) else &"punch_left"

	if has_lib and not _clip_lib.has_clip(chosen):
		return ""

	_punch_active = true
	_punch_clip = chosen
	_punch_time = 0.0
	_punch_next_is_right = (chosen == &"punch_left")
	_punch_combo_timer = PUNCH_COMBO_WINDOW

	if is_instance_valid(_arp_animator) and _arp_animator.has_method("trigger_punch"):
		_arp_animator.call("trigger_punch", String(chosen))

	# Inject dynamic punch whip impulse into the 3D hair spring-mass system!
	_apply_punch_hair_impulse(chosen)
	punch_triggered.emit(String(chosen))
	return String(chosen)


func is_punching() -> bool:
	return _punch_active


func get_active_punch_clip() -> String:
	return String(_punch_clip) if _punch_active else ""


func _apply_punch_hair_impulse(punch_clip: StringName) -> void:
	if punch_clip == &"punch_right":
		# Right cross: strong counter-clockwise torso snap whips hair right/back + tip snap
		_hair_vel += Vector3(0.95, 0.28, -1.05)
		_hair_sway_vel += Vector3(1.45, 0.34, -0.95)
	else:
		# Left jab: crisp clockwise torso snap whips hair left/back + tip snap
		_hair_vel += Vector3(-0.78, 0.22, -0.88)
		_hair_sway_vel += Vector3(-1.20, 0.26, -0.78)
	_hair_motion_energy = maxf(_hair_motion_energy, 0.85)


# -----------------------------------------------------------------------------
# Character Loading
# -----------------------------------------------------------------------------
func _get_roster_entry(character_id: String) -> Dictionary:
	var norm: String = character_id.to_lower().strip_edges()
	for entry: Dictionary in CHARACTER_ROSTER:
		if String(entry.get("id", "")).to_lower() == norm:
			return entry
	return CHARACTER_ROSTER[0]


func load_default_character() -> String:
	_scan_available_characters()
	if load_character("protagonist"):
		return _active_character_id
	if load_character("freya"):
		return _active_character_id
	push_warning("V5AnimationDriver: Neither %s nor Freya.glb found." % PROTAGONIST_GLB_PATH)
	return _active_character_id


func cycle_character() -> String:
	_scan_available_characters()
	if _available_ids.is_empty():
		if not is_instance_valid(_skeleton):
			load_default_character()
		return _active_character_id
	if _available_ids.size() == 1:
		if not is_instance_valid(_skeleton) or _active_character_id != _available_ids[0]:
			load_character(_available_ids[0])
		return _active_character_id
	var cur_idx: int = _available_ids.find(_active_character_id)
	var next_idx: int = (cur_idx + 1) % _available_ids.size()
	load_character(_available_ids[next_idx])
	return _active_character_id


func toggle_protagonist_freya() -> String:
	_scan_available_characters()
	var target_id: String = "freya" if _active_character_id == "protagonist" else "protagonist"
	if load_character(target_id):
		return _active_character_id
	return cycle_character()


func load_freya_from_path(glb_path: String) -> bool:
	var entry: Dictionary = _get_roster_entry("freya")
	return _load_character_model(glb_path, entry)


func load_protagonist_from_path(glb_path: String) -> bool:
	var entry: Dictionary = _get_roster_entry("protagonist")
	return _load_character_model(glb_path, entry)


func load_character(character_id: String = "protagonist") -> bool:
	var target: String = character_id.strip_edges()
	if target.to_lower().ends_with(".glb") or target.to_lower().ends_with(".gltf"):
		if target.to_lower().contains("protagonist"):
			return load_protagonist_from_path(target)
		return load_freya_from_path(target)

	var entry: Dictionary = _get_roster_entry(target)
	var resolved_path: String = _resolve_first_existing_path(entry.get("paths", []))
	if resolved_path.is_empty():
		return false
	return _load_character_model(resolved_path, entry)


func _load_character_model(glb_path: String, entry: Dictionary) -> bool:
	var model: Node3D = _instantiate_glb(glb_path)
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
	if bool(entry.get("use_hair_shader", false)):
		_setup_hair_physics_shader(_model_root)

	_active_character_id = String(entry.get("id", "protagonist"))
	_active_display_name = String(entry.get("display_name", "Protagonist (Streetwear)"))

	var skeletons: Array[Node] = _model_root.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		push_warning("V5AnimationDriver: Loaded %s without a Skeleton3D." % glb_path)
		return false

	_skeleton = skeletons[0] as Skeleton3D
	_cache_skeleton_bones(_skeleton)

	var has_lib: bool = false
	if bool(entry.get("use_freya_lib", false)) and _skeleton_is_rigify:
		has_lib = _setup_freya_locomotion_library(_model_root, _skeleton)

	if has_lib:
		_rig_mode = "freya_locomotion_lib"
	elif _skeleton_is_arp:
		_setup_arp_character_animator(_model_root, _skeleton)
		_rig_mode = "arp_procedural_fk" if _arp_animator != null else "arp_procedural"
	elif _skeleton_is_rigify:
		_rig_mode = "freya_skeletal"
	else:
		_rig_mode = "humanoid_procedural"

	reset_pose()
	character_loaded.emit(_active_character_id, _active_display_name, _rig_mode)
	return true


func get_resolved_bone_map() -> Dictionary:
	return _bone_map.duplicate()


## Resets transient states and immediately snaps Freya into her verified idle clip.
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
	_smoothed_speed = 0.0
	_prev_planar_speed = 0.0
	_smoothed_accel = 0.0
	_smoothed_turn_rate = 0.0
	_camera_look_yaw = 0.0
	_world_velocity_hint = Vector3.ZERO
	_has_world_velocity_hint = false
	_norm_stride_phase = 0.0
	_stride_phase = 0.0
	_jump_time = 0.0
	_was_airborne = false
	_punch_active = false
	_punch_clip = &""
	_punch_time = 0.0
	_punch_next_is_right = false
	_punch_combo_timer = 0.0
	_hair_pos = Vector3.ZERO
	_hair_vel = Vector3.ZERO
	_hair_sway_pos = Vector3.ZERO
	_hair_sway_vel = Vector3.ZERO
	_hair_motion_energy = 0.0
	_last_state = "idle"
	_current_state = "idle"
	_current_planar_speed = 0.0
	_current_vertical_velocity = 0.0
	_current_turn_rate = 0.0

	if is_instance_valid(_arp_animator) and _arp_animator.has_method("reset_pose"):
		_arp_animator.call("reset_pose")

	if is_instance_valid(_skeleton):
		_skeleton.reset_bone_poses()
		for b_idx: int in _bone_rest_q.keys():
			_bone_pose_cache[b_idx] = _bone_rest_q[b_idx]
		var hips_idx: int = _bone_map.get("hips", -1)
		if hips_idx >= 0:
			_hips_pos_cache = _bone_rest_pos.get(hips_idx, Vector3.ZERO)
		_apply_skeletal_frame(0.0, "idle", 0.0, 0.0, 0.0, _current_walk_speed, _current_sprint_speed, true)
		_update_hair_physics(0.0, "idle", 0.0, 0.0, 0.0, true)

	if is_instance_valid(_visual_carrier):
		_visual_carrier.visible = true
		_visual_carrier.position = Vector3(0.0, _base_carrier_y + _smoothed_y_offset, 0.0)
		_visual_carrier.rotation = Vector3.ZERO
		_visual_carrier.scale = Vector3.ONE
	if is_instance_valid(_model_root):
		_model_root.visible = true
		_model_root.position = Vector3.ZERO


func notify_landed(impact_speed_mps: float) -> void:
	_land_impact_strength = clampf(impact_speed_mps / 10.0, 0.28, 1.0)
	if is_instance_valid(_arp_animator) and _arp_animator.has_method("notify_landed"):
		_arp_animator.call("notify_landed", impact_speed_mps)
	_was_airborne = false
	# Downward hair bounce impulse on landing
	_hair_vel.y -= clampf(impact_speed_mps * 0.14, 0.35, 1.4)
	_hair_vel.z -= clampf(impact_speed_mps * 0.04, 0.08, 0.35)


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


## Optional GTA-5 motion context from V5PlayerController: world velocity vector
## (for directional hair physics), camera-relative head look yaw, and forward accel.
func set_gta5_motion_context(
	world_velocity: Vector3,
	look_yaw_offset: float = 0.0,
	forward_accel: float = 0.0
) -> void:
	_world_velocity_hint = world_velocity
	_has_world_velocity_hint = true
	_camera_look_yaw = clampf(look_yaw_offset, -MAX_HEAD_LOOK_RAD * 2.0, MAX_HEAD_LOOK_RAD * 2.0)
	if is_finite(forward_accel):
		_smoothed_accel = lerpf(_smoothed_accel, clampf(forward_accel, -8.0, 8.0), 0.35)


func set_locomotion_state(
	state: String,
	planar_speed: float = 0.0,
	vertical_velocity: float = 0.0,
	turn_rate: float = 0.0,
	walk_speed: float = WALK_REF_SPEED,
	sprint_speed: float = RUN_REF_SPEED
) -> void:
	_current_state = _normalize_state(state)
	_current_planar_speed = planar_speed
	_current_vertical_velocity = vertical_velocity
	_current_turn_rate = turn_rate
	_current_walk_speed = walk_speed
	_current_sprint_speed = sprint_speed


func update_locomotion(
	delta: float,
	state: String,
	planar_speed: float,
	vertical_velocity: float,
	turn_rate: float,
	walk_speed: float,
	sprint_speed: float
) -> void:
	var norm_state: String = _normalize_state(state)
	_current_state = norm_state
	_current_planar_speed = planar_speed
	_current_vertical_velocity = vertical_velocity
	_current_turn_rate = turn_rate
	_current_walk_speed = walk_speed
	_current_sprint_speed = sprint_speed
	_updated_this_frame = true

	# Allow direct punch state driving (e.g. from QA scripts calling update_locomotion("punch_left", ...))
	if norm_state == "punch_left" or norm_state == "punch_right":
		if not _punch_active or String(_punch_clip) != norm_state:
			trigger_punch(norm_state)

	_step_skeletal_animation(
		delta,
		norm_state,
		planar_speed,
		vertical_velocity,
		turn_rate,
		walk_speed,
		sprint_speed
	)


func _normalize_state(raw_state: String) -> String:
	var s: String = raw_state.to_lower().strip_edges()
	if s == "sprint":
		return "run"
	if s.is_empty():
		return "idle"
	return s


func _step_skeletal_animation(
	delta: float,
	state: String,
	planar_speed: float,
	vertical_velocity: float,
	turn_rate: float,
	walk_speed: float,
	sprint_speed: float
) -> void:
	if not is_instance_valid(_visual_carrier) or not is_instance_valid(_skeleton):
		return

	# Invariant: Freya NEVER disappears and NEVER drifts in X/Z.
	_visual_carrier.visible = true
	_visual_carrier.position.x = 0.0
	_visual_carrier.position.z = 0.0
	if is_instance_valid(_model_root):
		_model_root.visible = true
		_model_root.position = Vector3.ZERO

	var dt: float = clampf(delta, 0.0, 0.1)
	_idle_time += dt
	_last_state = state

	# Smooth GTA-5 momentum (~0.22s exponential transition)
	var raw_accel: float = (planar_speed - _prev_planar_speed) / maxf(dt, 0.001)
	_prev_planar_speed = planar_speed
	var speed_alpha: float = 1.0 - exp(-dt / SPEED_SMOOTH_TAU)
	_smoothed_speed = lerpf(_smoothed_speed, maxf(planar_speed, 0.0), speed_alpha)
	_smoothed_accel = lerpf(_smoothed_accel, clampf(raw_accel, -8.0, 8.0), 1.0 - exp(-dt / 0.10))
	_smoothed_turn_rate = lerpf(_smoothed_turn_rate, clampf(turn_rate, -6.0, 6.0), 1.0 - exp(-dt / 0.09))

	if _land_impact_strength > 0.0 and state != "land":
		_land_impact_strength = maxf(0.0, _land_impact_strength - dt * 3.5)

	# Advance punch overlay timer & combo window
	if _punch_active:
		_punch_time += dt
		var punch_len: float = _get_punch_duration(_punch_clip)
		if _punch_time >= punch_len:
			_punch_active = false
			_punch_clip = &""
			_punch_time = 0.0
			_punch_combo_timer = PUNCH_COMBO_WINDOW
	elif _punch_combo_timer > 0.0:
		_punch_combo_timer = maxf(0.0, _punch_combo_timer - dt)
		if _punch_combo_timer <= 0.0:
			_punch_next_is_right = false

	# Advance jump clip clock cleanly whenever airborne
	var is_airborne: bool = state in ["jump_takeoff", "jump", "air", "fall"]
	if is_airborne:
		if not _was_airborne:
			_jump_time = 0.0
			_was_airborne = true
		var jump_len: float = _clip_lib.get_clip_length(&"jump") if _clip_lib != null else 0.75
		_jump_time = minf(_jump_time + dt, jump_len)
	else:
		_was_airborne = false

	# Advance synchronized normalized stride phase [0, 1) across Walk -> Jog -> Run
	var loco_w: Vector4 = _compute_ground_loco_weights(state, _smoothed_speed, walk_speed, sprint_speed)
	var move_w: float = loco_w.y + loco_w.z + loco_w.w
	var is_ground_loco: bool = state in ["idle", "walk", "jog", "run", "land", "punch_left", "punch_right"]
	if is_ground_loco and move_w > 0.005 and _smoothed_speed >= 0.05:
		var walk_len: float = _clip_lib.get_clip_length(&"walk") if _clip_lib != null else 1.05
		var jog_len: float = _clip_lib.get_clip_length(&"jog") if _clip_lib != null else 0.72
		var run_len: float = _clip_lib.get_clip_length(&"run") if _clip_lib != null else 0.54
		var blended_period: float = (loco_w.y * walk_len + loco_w.z * jog_len + loco_w.w * run_len) / move_w
		var authored_speed: float = (loco_w.y * WALK_REF_SPEED + loco_w.z * JOG_REF_SPEED + loco_w.w * RUN_REF_SPEED) / move_w
		var speed_ratio: float = clampf(_smoothed_speed / maxf(authored_speed, 0.5), 0.65, 1.30)
		_norm_stride_phase = fposmod(_norm_stride_phase + (dt * speed_ratio) / maxf(blended_period, 0.25), 1.0)
		_stride_phase = _norm_stride_phase * TAU
	elif state == "crouch_walk":
		_stride_phase = fposmod(_stride_phase + dt * clampf(planar_speed / maxf(walk_speed, 0.1), 0.25, 1.0) * 5.0, TAU)
		_norm_stride_phase = _stride_phase / TAU
	elif state == "strafe":
		_stride_phase = fposmod(_stride_phase + dt * clampf(planar_speed / maxf(walk_speed, 0.1), 0.4, 1.35) * 7.0, TAU)
		_norm_stride_phase = _stride_phase / TAU
	elif state == "turn_left" or state == "turn_right":
		_stride_phase = fposmod(_stride_phase + dt * 5.2, TAU)
		_norm_stride_phase = _stride_phase / TAU

	_apply_skeletal_frame(dt, state, planar_speed, vertical_velocity, turn_rate, walk_speed, sprint_speed, false)
	_update_hair_physics(dt, state, planar_speed, vertical_velocity, turn_rate, false)
	_has_world_velocity_hint = false


# -----------------------------------------------------------------------------
# GTA-5 Continuous Speed-Blended Weights & 54-Track Clip Evaluation
# -----------------------------------------------------------------------------
func _compute_ground_loco_weights(state: String, speed: float, walk_speed: float, sprint_speed: float) -> Vector4:
	# Returns Vector4(w_idle, w_walk, w_jog, w_run) summing to 1.0
	var walk_ref: float = clampf(walk_speed, 1.8, 2.5)
	var jog_ref: float = JOG_REF_SPEED
	var run_ref: float = maxf(sprint_speed, 5.6)

	var eff_speed: float = maxf(speed, 0.0)
	if state == "idle" and eff_speed < 0.08:
		return Vector4(1.0, 0.0, 0.0, 0.0)
	if state == "run" and eff_speed < jog_ref:
		eff_speed = maxf(eff_speed, jog_ref)

	var w_idle: float = 0.0
	var w_walk: float = 0.0
	var w_jog: float = 0.0
	var w_run: float = 0.0

	if eff_speed <= 0.08:
		w_idle = 1.0
	elif eff_speed < walk_ref:
		var t: float = smoothstep(0.08, walk_ref, eff_speed)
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


func _compute_punch_blend_weight() -> float:
	if not _punch_active or _punch_clip == &"":
		return 0.0
	if _clip_lib != null and _clip_lib.is_configured() and not _clip_lib.has_clip(_punch_clip):
		return 0.0
	var clip_len: float = _get_punch_duration(_punch_clip)
	var w_in: float = clampf(_punch_time / PUNCH_BLEND_IN, 0.0, 1.0)
	var w_out: float = clampf((clip_len - _punch_time) / PUNCH_BLEND_OUT, 0.0, 1.0)
	var raw_w: float = minf(w_in, w_out)
	return raw_w * raw_w * (3.0 - 2.0 * raw_w)


func _apply_skeletal_frame(
	delta: float,
	state: String,
	planar_speed: float,
	vertical_velocity: float,
	turn_rate: float,
	walk_speed: float,
	sprint_speed: float,
	snap_immediately: bool
) -> void:
	var has_lib: bool = _clip_lib != null and _clip_lib.is_configured()
	var is_airborne: bool = state in ["jump_takeoff", "jump", "air", "fall"]
	var is_clip_loco: bool = state in ["idle", "walk", "jog", "run", "land", "punch_left", "punch_right"]
	var loco_w: Vector4 = _compute_ground_loco_weights(
		state,
		_smoothed_speed if not snap_immediately else planar_speed,
		walk_speed,
		sprint_speed
	)
	var punch_w: float = _compute_punch_blend_weight() if not is_airborne else 0.0

	# Mirror dominant clip into AnimationPlayer for inspector/QA visibility
	if has_lib:
		var walk_t: float = _norm_stride_phase * _clip_lib.get_clip_length(&"walk")
		var jog_t: float = _norm_stride_phase * _clip_lib.get_clip_length(&"jog")
		var run_t: float = _norm_stride_phase * _clip_lib.get_clip_length(&"run")
		if punch_w > 0.25:
			_clip_lib.sync_player_state(_punch_clip, _punch_time)
		elif is_airborne:
			_clip_lib.sync_player_state(&"jump", _jump_time)
		elif loco_w.w >= loco_w.z and loco_w.w >= loco_w.y and loco_w.w >= loco_w.x:
			_clip_lib.sync_player_state(&"run", run_t)
		elif loco_w.z >= loco_w.y and loco_w.z >= loco_w.x:
			_clip_lib.sync_player_state(&"jog", jog_t)
		elif loco_w.y >= loco_w.x:
			_clip_lib.sync_player_state(&"walk", walk_t)
		else:
			_clip_lib.sync_player_state(&"idle", _idle_time)

	# Choose exponential smoothing time constant
	var tau: float = GROUND_POSE_TAU
	if punch_w > 0.01:
		tau = PUNCH_POSE_TAU
	elif is_airborne or state in ["land_roll", "land"]:
		tau = JUMP_POSE_TAU
	var bone_blend: float = 1.0 if snap_immediately else clampf(1.0 - exp(-delta / tau), 0.0, 1.0)

	var hips_idx: int = _bone_map.get("hips", -1)
	var carrier_y_offset: float = 0.0
	var carrier_pitch: float = 0.0
	var carrier_roll: float = 0.0
	var carrier_scale: Vector3 = Vector3.ONE

	if has_lib and (is_clip_loco or is_airborne):
		# Precompute subtle non-destructive GTA-5 turn banking (±6° max) & camera head-look (±15° max)
		var move_intensity: float = clampf(loco_w.y * 0.45 + loco_w.z * 0.75 + loco_w.w * 1.0, 0.0, 1.0)
		var bank_scale: float = (0.30 + 0.70 * move_intensity) * (1.0 - punch_w)
		var turn_bank: float = clampf(-_smoothed_turn_rate * 0.032 * bank_scale, -MAX_TURN_BANK_RAD, MAX_TURN_BANK_RAD)
		var head_look_yaw: float = clampf(_camera_look_yaw * 0.55 + _smoothed_turn_rate * 0.06, -MAX_HEAD_LOOK_RAD, MAX_HEAD_LOOK_RAD) * (1.0 - punch_w * 0.85)

		var idle_t: float = _idle_time
		var walk_t: float = _norm_stride_phase * _clip_lib.get_clip_length(&"walk")
		var jog_t: float = _norm_stride_phase * _clip_lib.get_clip_length(&"jog")
		var run_t: float = _norm_stride_phase * _clip_lib.get_clip_length(&"run")

		# 1. Pelvis (DEF-spine) root position track blended directly across clips
		if hips_idx >= 0:
			var rest_hips: Vector3 = _bone_rest_pos.get(hips_idx, Vector3.ZERO)
			var target_hips_pos: Vector3
			if is_airborne:
				target_hips_pos = _clip_lib.sample_hips_pos(&"jump", _jump_time, rest_hips)
			else:
				target_hips_pos = _blend_ground_hips_pos(loco_w, idle_t, walk_t, jog_t, run_t, rest_hips)
				if punch_w > 0.001:
					var punch_hips: Vector3 = _clip_lib.sample_hips_pos(_punch_clip, _punch_time, rest_hips)
					target_hips_pos = target_hips_pos.lerp(punch_hips, punch_w)
			_hips_pos_cache = target_hips_pos if snap_immediately else _hips_pos_cache.lerp(target_hips_pos, bone_blend)
			_skeleton.set_bone_pose_position(hips_idx, _hips_pos_cache)

		# 2. Pure quaternion-interpolated blending across ALL 53 tracked bones (incl. fingers!)
		var spine_idx: int = _bone_map.get("spine", -1)
		var spine1_idx: int = _bone_map.get("spine1", -1)
		var spine2_idx: int = _bone_map.get("spine2", -1)
		var neck_idx: int = _bone_map.get("neck", -1)
		var neck1_idx: int = _bone_map.get("neck1", -1)
		var head_idx: int = _bone_map.get("head", -1)

		for b_idx: int in _clip_lib.get_tracked_bones():
			var rest_q: Quaternion = _bone_rest_q.get(b_idx, Quaternion.IDENTITY)
			var target_q: Quaternion
			if is_airborne:
				target_q = _clip_lib.sample_rot(&"jump", b_idx, _jump_time, rest_q)
			else:
				target_q = _blend_ground_bone_q(b_idx, loco_w, idle_t, walk_t, jog_t, run_t, rest_q)
				if punch_w > 0.001:
					var punch_q: Quaternion = _clip_lib.sample_rot(_punch_clip, b_idx, _punch_time, rest_q)
					target_q = target_q.slerp(punch_q, punch_w).normalized()

			# Subtle non-destructive turn banking (±6° total) & head-look (±15° total) ONLY
			if absf(turn_bank) > 0.0005:
				if b_idx == hips_idx:
					target_q = _apply_model_delta_to_q(b_idx, target_q, Vector3(0.0, 0.0, turn_bank * 0.40))
				elif b_idx == spine_idx:
					target_q = _apply_model_delta_to_q(b_idx, target_q, Vector3(0.0, 0.0, turn_bank * 0.20))
				elif b_idx == spine1_idx:
					target_q = _apply_model_delta_to_q(b_idx, target_q, Vector3(0.0, 0.0, turn_bank * 0.20))
				elif b_idx == spine2_idx:
					target_q = _apply_model_delta_to_q(b_idx, target_q, Vector3(0.0, 0.0, turn_bank * 0.20))
			if absf(head_look_yaw) > 0.0005:
				if b_idx == neck_idx:
					target_q = _apply_model_delta_to_q(b_idx, target_q, Vector3(0.0, head_look_yaw * 0.30, 0.0))
				elif b_idx == neck1_idx:
					target_q = _apply_model_delta_to_q(b_idx, target_q, Vector3(0.0, head_look_yaw * 0.20, 0.0))
				elif b_idx == head_idx:
					target_q = _apply_model_delta_to_q(b_idx, target_q, Vector3(0.0, head_look_yaw * 0.50, 0.0))

			var prev_q: Quaternion = _bone_pose_cache.get(b_idx, rest_q)
			var smoothed_q: Quaternion = target_q if snap_immediately else prev_q.slerp(target_q, bone_blend).normalized()
			_bone_pose_cache[b_idx] = smoothed_q
			_skeleton.set_bone_pose_rotation(b_idx, smoothed_q)
	elif is_instance_valid(_arp_animator) and _arp_animator.has_method("update_animation"):
		if _arp_animator.has_method("set_motion_context"):
			_arp_animator.call("set_motion_context", _camera_look_yaw, _roll_progress, _interact_progress, _strafe_dir, _driving_steer)
		_arp_animator.call("update_animation", delta, state, planar_speed, vertical_velocity, turn_rate, walk_speed, sprint_speed, snap_immediately)
		if state == "slide":
			carrier_y_offset = -0.10
		elif state == "land_roll":
			var roll_arc: float = sin(_roll_progress * PI)
			carrier_pitch = _roll_progress * TAU
			carrier_roll = roll_arc * 0.18
			carrier_y_offset = -0.32 * roll_arc
		elif state == "driving":
			carrier_y_offset = -0.14
			carrier_scale = Vector3(0.96, 0.90, 0.96)
	else:
		# Special auxiliary states (crouch, slide, land_roll, strafe, turn_in_place, interact, driving)
		var j: Dictionary = _compute_special_state_targets(state, planar_speed, vertical_velocity, turn_rate, walk_speed, sprint_speed)
		if hips_idx >= 0:
			var base_hips_pos: Vector3 = _bone_rest_pos.get(hips_idx, Vector3.ZERO)
			var target_hips_pos: Vector3 = base_hips_pos + (j.get("hips_offset", Vector3.ZERO) as Vector3)
			_hips_pos_cache = target_hips_pos if snap_immediately else _hips_pos_cache.lerp(target_hips_pos, bone_blend)
			_skeleton.set_bone_pose_position(hips_idx, _hips_pos_cache)

		var bone_keys: Array[String] = [
			"hips", "spine", "spine1", "spine2", "neck", "neck1", "head",
			"shoulder_l", "arm_l", "forearm_l", "hand_l",
			"shoulder_r", "arm_r", "forearm_r", "hand_r",
			"upleg_l", "leg_l", "foot_l", "toe_l",
			"upleg_r", "leg_r", "foot_r", "toe_r",
		]
		var driven_set: Dictionary = {}
		for key: String in bone_keys:
			var b_idx: int = _bone_map.get(key, -1)
			if b_idx < 0:
				continue
			driven_set[b_idx] = true
			var euler: Vector3 = j.get(key + "_rot", Vector3.ZERO)
			var target_q: Quaternion = _compute_procedural_bone_q(key, b_idx, euler)
			var prev_q: Quaternion = _bone_pose_cache.get(b_idx, _bone_rest_q.get(b_idx, Quaternion.IDENTITY))
			var smoothed_q: Quaternion = target_q if snap_immediately else prev_q.slerp(target_q, bone_blend).normalized()
			_bone_pose_cache[b_idx] = smoothed_q
			_skeleton.set_bone_pose_rotation(b_idx, smoothed_q)

		# Keep finger bones naturally relaxed from idle clip during special states
		if has_lib:
			for b_idx: int in _clip_lib.get_tracked_bones():
				if driven_set.has(b_idx):
					continue
				var rest_q: Quaternion = _bone_rest_q.get(b_idx, Quaternion.IDENTITY)
				var finger_q: Quaternion = _clip_lib.sample_rot(&"idle", b_idx, _idle_time, rest_q)
				var prev_q: Quaternion = _bone_pose_cache.get(b_idx, rest_q)
				var smoothed_q: Quaternion = finger_q if snap_immediately else prev_q.slerp(finger_q, bone_blend).normalized()
				_bone_pose_cache[b_idx] = smoothed_q
				_skeleton.set_bone_pose_rotation(b_idx, smoothed_q)

		carrier_y_offset = float(j.get("carrier_y_offset", 0.0))
		carrier_pitch = float(j.get("carrier_pitch", 0.0))
		carrier_roll = float(j.get("carrier_roll", 0.0))
		carrier_scale = j.get("carrier_scale", Vector3.ONE)

	# 3. Carrier vertical grounding & roll/pitch
	var carrier_blend: float = 1.0 if snap_immediately else clampf(1.0 - exp(-delta / 0.08), 0.0, 1.0)
	_smoothed_y_offset = lerpf(_smoothed_y_offset, carrier_y_offset, carrier_blend)
	if state == "land_roll" or snap_immediately:
		_smoothed_pitch = carrier_pitch
	else:
		_smoothed_pitch = lerp_angle(_smoothed_pitch, carrier_pitch, carrier_blend)
	_smoothed_roll = lerpf(_smoothed_roll, carrier_roll, carrier_blend)
	_smoothed_scale = _smoothed_scale.lerp(carrier_scale, carrier_blend)

	if is_instance_valid(_visual_carrier):
		_visual_carrier.position = Vector3(0.0, _base_carrier_y + _smoothed_y_offset, 0.0)
		_visual_carrier.rotation = Vector3(_smoothed_pitch, 0.0, _smoothed_roll)
		_visual_carrier.scale = _smoothed_scale


func _blend_ground_bone_q(
	bone_idx: int,
	loco_w: Vector4,
	idle_t: float,
	walk_t: float,
	jog_t: float,
	run_t: float,
	rest_q: Quaternion
) -> Quaternion:
	var w_idle: float = loco_w.x
	var w_walk: float = loco_w.y
	var w_jog: float = loco_w.z
	var w_run: float = loco_w.w

	var w_move: float = w_walk + w_jog + w_run
	if w_move <= 0.0001:
		return _clip_lib.sample_rot(&"idle", bone_idx, idle_t, rest_q)

	var move_q: Quaternion
	var w_fast: float = w_jog + w_run
	if w_fast <= 0.0001:
		move_q = _clip_lib.sample_rot(&"walk", bone_idx, walk_t, rest_q)
	elif w_walk <= 0.0001:
		if w_run <= 0.0001:
			move_q = _clip_lib.sample_rot(&"jog", bone_idx, jog_t, rest_q)
		elif w_jog <= 0.0001:
			move_q = _clip_lib.sample_rot(&"run", bone_idx, run_t, rest_q)
		else:
			var jog_q: Quaternion = _clip_lib.sample_rot(&"jog", bone_idx, jog_t, rest_q)
			var run_q: Quaternion = _clip_lib.sample_rot(&"run", bone_idx, run_t, rest_q)
			move_q = jog_q.slerp(run_q, w_run / w_fast).normalized()
	else:
		var walk_q: Quaternion = _clip_lib.sample_rot(&"walk", bone_idx, walk_t, rest_q)
		var fast_q: Quaternion
		if w_run <= 0.0001:
			fast_q = _clip_lib.sample_rot(&"jog", bone_idx, jog_t, rest_q)
		elif w_jog <= 0.0001:
			fast_q = _clip_lib.sample_rot(&"run", bone_idx, run_t, rest_q)
		else:
			var jog_q: Quaternion = _clip_lib.sample_rot(&"jog", bone_idx, jog_t, rest_q)
			var run_q: Quaternion = _clip_lib.sample_rot(&"run", bone_idx, run_t, rest_q)
			fast_q = jog_q.slerp(run_q, w_run / w_fast).normalized()
		move_q = walk_q.slerp(fast_q, w_fast / w_move).normalized()

	if w_idle <= 0.0001:
		return move_q
	var idle_q: Quaternion = _clip_lib.sample_rot(&"idle", bone_idx, idle_t, rest_q)
	return idle_q.slerp(move_q, w_move).normalized()


func _blend_ground_hips_pos(
	loco_w: Vector4,
	idle_t: float,
	walk_t: float,
	jog_t: float,
	run_t: float,
	rest_pos: Vector3
) -> Vector3:
	var out := Vector3.ZERO
	if loco_w.x > 0.0001:
		out += _clip_lib.sample_hips_pos(&"idle", idle_t, rest_pos) * loco_w.x
	if loco_w.y > 0.0001:
		out += _clip_lib.sample_hips_pos(&"walk", walk_t, rest_pos) * loco_w.y
	if loco_w.z > 0.0001:
		out += _clip_lib.sample_hips_pos(&"jog", jog_t, rest_pos) * loco_w.z
	if loco_w.w > 0.0001:
		out += _clip_lib.sample_hips_pos(&"run", run_t, rest_pos) * loco_w.w
	return out


func _apply_model_delta_to_q(bone_idx: int, base_q: Quaternion, model_euler: Vector3) -> Quaternion:
	if model_euler.length_squared() < 1e-8:
		return base_q
	var global_rest_q: Quaternion = _bone_global_rest_q.get(bone_idx, Quaternion.IDENTITY)
	var model_delta_q: Quaternion = Quaternion.from_euler(model_euler)
	var local_delta_q: Quaternion = (global_rest_q.inverse() * model_delta_q * global_rest_q).normalized()
	return (base_q * local_delta_q).normalized()


func _compute_procedural_bone_q(key: String, bone_idx: int, model_euler: Vector3) -> Quaternion:
	var rest_q: Quaternion = _bone_rest_q.get(bone_idx, Quaternion.IDENTITY)
	var global_rest_q: Quaternion = _bone_global_rest_q.get(bone_idx, Quaternion.IDENTITY)
	var local_delta_q: Quaternion
	if _skeleton_is_rigify and (key == "forearm_l" or key == "forearm_r"):
		local_delta_q = Quaternion(Vector3.RIGHT, -model_euler.x).normalized()
	elif not _skeleton_is_rigify and (key == "forearm_l" or key == "forearm_r"):
		var hinge_axis: Vector3 = _forearm_hinge_axis_l if key == "forearm_l" else _forearm_hinge_axis_r
		var bend_q: Quaternion = Quaternion(hinge_axis, -model_euler.x).normalized()
		local_delta_q = (global_rest_q.inverse() * bend_q * global_rest_q).normalized()
	else:
		var model_delta_q: Quaternion = Quaternion.from_euler(model_euler)
		local_delta_q = (global_rest_q.inverse() * model_delta_q * global_rest_q).normalized()
	return (rest_q * local_delta_q).normalized()


## Auxiliary biomechanical targets for non-library special states
## (slide, crouch, crouch_walk, land_roll, strafe, turn_left/right, interact, driving).
func _compute_special_state_targets(
	state: String,
	planar_speed: float,
	vertical_velocity: float,
	turn_rate: float,
	walk_speed: float,
	sprint_speed: float
) -> Dictionary:
	var out: Dictionary = {}
	var arm_adduct_l: float = -0.56 if _skeleton_is_rigify else _rest_arm_adduct_l
	var arm_adduct_r: float = 0.56 if _skeleton_is_rigify else _rest_arm_adduct_r
	var turn_bank: float = clampf(-turn_rate * 0.032, -MAX_TURN_BANK_RAD, MAX_TURN_BANK_RAD)
	var look_turn_yaw: float = clampf(turn_rate * 0.08 + _camera_look_yaw * 0.45, -MAX_HEAD_LOOK_RAD, MAX_HEAD_LOOK_RAD)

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
	var forearm_l_rot := Vector3(-0.34, 0.0, 0.0)
	var hand_l_rot := Vector3(0.0, 0.0, -0.05)

	var shoulder_r_rot := Vector3.ZERO
	var arm_r_rot := Vector3(0.0, 0.0, arm_adduct_r)
	var forearm_r_rot := Vector3(-0.34, 0.0, 0.0)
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
		"idle", "walk", "jog", "run", "land", "punch_left", "punch_right":
			var loco_w: Vector4 = _compute_ground_loco_weights(state, _smoothed_speed, walk_speed, sprint_speed)
			var move_w: float = clampf(loco_w.y + loco_w.z + loco_w.w, 0.0, 1.0)
			var pace: float = loco_w.y * 0.45 + loco_w.z * 0.78 + loco_w.w * 1.15
			var breath: float = sin(_idle_time * 2.0)
			var sway_idle: float = sin(_idle_time * 0.9)
			var ph: float = _stride_phase
			var s: float = sin(ph)
			var c: float = cos(ph)
			var dbl: float = -cos(ph * 2.0)

			# Smoothly blended Idle -> Walk -> Jog -> Run GTA-style biomechanics
			var bob_y: float = lerpf(breath * 0.006, dbl * (0.022 + 0.028 * pace) - 0.015 * pace, move_w)
			var hip_lat: float = lerpf(sway_idle * 0.008, -s * (0.018 + 0.014 * pace), move_w)
			var forward_lean: float = lerpf(0.015, 0.06 + 0.14 * pace, move_w)
			var hip_yaw: float = -s * (0.08 + 0.07 * pace) * move_w
			var chest_yaw: float = s * (0.09 + 0.08 * pace) * move_w

			hips_offset = Vector3(hip_lat, bob_y, 0.0)
			hips_rot = Vector3(forward_lean * 0.35, hip_yaw, -s * 0.035 * move_w + turn_bank * 0.40)
			spine_rot = Vector3(forward_lean * 0.30 + breath * 0.012 * (1.0 - move_w), chest_yaw * 0.35, turn_bank * 0.25)
			spine1_rot = Vector3(forward_lean * 0.25 + breath * 0.012 * (1.0 - move_w), chest_yaw * 0.35, turn_bank * 0.20)
			spine2_rot = Vector3(forward_lean * 0.20 + breath * 0.010 * (1.0 - move_w), chest_yaw * 0.30, turn_bank * 0.15)
			neck_rot = Vector3(-forward_lean * 0.35, look_turn_yaw * 0.40 - chest_yaw * 0.25, 0.0)
			head_rot = Vector3(-forward_lean * 0.30, look_turn_yaw * 0.60 - chest_yaw * 0.25, 0.0)

			# Naturally lowered arms at sides with stride swing (never stuck in T-pose)
			var arm_swing: float = (0.34 + 0.56 * pace) * move_w
			var elbow_base: float = lerpf(-0.20, -0.45 - 0.55 * pace, move_w)
			shoulder_l_rot = Vector3(0.0, s * 0.04 * move_w, 0.0)
			shoulder_r_rot = Vector3(0.0, -s * 0.04 * move_w, 0.0)
			arm_l_rot = Vector3(s * arm_swing + 0.04 * (1.0 - move_w), 0.0, arm_adduct_l)
			arm_r_rot = Vector3(-s * arm_swing + 0.04 * (1.0 - move_w), 0.0, arm_adduct_r)
			forearm_l_rot = Vector3(elbow_base - maxf(0.0, -s) * 0.32 * pace, 0.0, 0.0)
			forearm_r_rot = Vector3(elbow_base - maxf(0.0, s) * 0.32 * pace, 0.0, 0.0)

			# Grounded leg stride with knee lift and toe push-off
			var thigh_amp: float = (0.42 + 0.44 * pace) * move_w
			var knee_swing_l: float = maxf(0.0, c) * (0.58 + 0.48 * pace) * move_w
			var knee_swing_r: float = maxf(0.0, -c) * (0.58 + 0.48 * pace) * move_w
			upleg_l_rot = Vector3(-s * thigh_amp - 0.04 * move_w, 0.0, 0.02 * (1.0 - move_w))
			upleg_r_rot = Vector3(s * thigh_amp - 0.04 * move_w, 0.0, -0.02 * (1.0 - move_w))
			leg_l_rot = Vector3(0.04 + knee_swing_l, 0.0, 0.0)
			leg_r_rot = Vector3(0.04 + knee_swing_r, 0.0, 0.0)
			foot_l_rot = Vector3(s * 0.20 * move_w - knee_swing_l * 0.22, 0.0, 0.0)
			foot_r_rot = Vector3(-s * 0.20 * move_w - knee_swing_r * 0.22, 0.0, 0.0)
			toe_l_rot = Vector3(-maxf(0.0, -s) * 0.32 * move_w, 0.0, 0.0)
			toe_r_rot = Vector3(-maxf(0.0, s) * 0.32 * move_w, 0.0, 0.0)

			# Landing impact knee absorption
			if state == "land" or _land_impact_strength > 0.02:
				var imp: float = _land_impact_strength if _land_impact_strength > 0.02 else 0.45
				hips_offset.y -= 0.16 * imp
				hips_rot.x += 0.10 * imp
				spine_rot.x += 0.08 * imp
				spine1_rot.x += 0.06 * imp
				upleg_l_rot.x -= 0.38 * imp
				upleg_r_rot.x -= 0.38 * imp
				leg_l_rot.x += 0.72 * imp
				leg_r_rot.x += 0.72 * imp
				foot_l_rot.x -= 0.30 * imp
				foot_r_rot.x -= 0.30 * imp
				arm_l_rot.z += 0.22 * imp
				arm_r_rot.z -= 0.22 * imp

			# Punch combat overlay (Left Jab -> Right Cross)
			var pw: float = _compute_punch_blend_weight()
			if pw > 0.001:
				var p_len: float = maxf(_get_punch_duration(_punch_clip), 0.1)
				var p_norm: float = clampf(_punch_time / p_len, 0.0, 1.0)
				var strike_arc: float = sin(clampf(p_norm * 1.45, 0.0, 1.0) * PI)
				var is_right: bool = (_punch_clip == &"punch_right")
				var twist_sign: float = 1.0 if is_right else -1.0
				hips_rot.y = lerpf(hips_rot.y, twist_sign * 0.28 * strike_arc, pw)
				spine_rot.y = lerpf(spine_rot.y, twist_sign * 0.22 * strike_arc, pw)
				spine1_rot.y = lerpf(spine1_rot.y, twist_sign * 0.24 * strike_arc, pw)
				spine2_rot.y = lerpf(spine2_rot.y, twist_sign * 0.26 * strike_arc, pw)
				spine2_rot.x = lerpf(spine2_rot.x, 0.12 * strike_arc, pw)
				head_rot.y = lerpf(head_rot.y, -twist_sign * 0.45 * strike_arc, pw)
				if is_right:
					arm_r_rot = arm_r_rot.lerp(Vector3(-1.42 * strike_arc - 0.25, -0.18 * strike_arc, arm_adduct_r - 0.12 * strike_arc), pw)
					forearm_r_rot = forearm_r_rot.lerp(Vector3(-0.12 - 0.95 * (1.0 - strike_arc), 0.0, 0.0), pw)
					arm_l_rot = arm_l_rot.lerp(Vector3(-0.62, 0.18, arm_adduct_l + 0.08), pw)
					forearm_l_rot = forearm_l_rot.lerp(Vector3(-1.35, 0.0, 0.0), pw)
				else:
					arm_l_rot = arm_l_rot.lerp(Vector3(-1.38 * strike_arc - 0.22, 0.16 * strike_arc, arm_adduct_l + 0.12 * strike_arc), pw)
					forearm_l_rot = forearm_l_rot.lerp(Vector3(-0.12 - 0.90 * (1.0 - strike_arc), 0.0, 0.0), pw)
					arm_r_rot = arm_r_rot.lerp(Vector3(-0.62, -0.18, arm_adduct_r - 0.08), pw)
					forearm_r_rot = forearm_r_rot.lerp(Vector3(-1.35, 0.0, 0.0), pw)

		"jump_takeoff":
			hips_offset = Vector3(0.0, -0.14, 0.0)
			hips_rot = Vector3(0.14, 0.0, 0.0)
			spine_rot = Vector3(0.10, 0.0, 0.0)
			spine1_rot = Vector3(0.08, 0.0, 0.0)
			neck_rot = Vector3(-0.14, 0.0, 0.0)
			head_rot = Vector3(-0.12, look_turn_yaw * 0.4, 0.0)
			arm_l_rot = Vector3(0.45, 0.0, arm_adduct_l + 0.12)
			arm_r_rot = Vector3(0.45, 0.0, arm_adduct_r - 0.12)
			forearm_l_rot = Vector3(-0.55, 0.0, 0.0)
			forearm_r_rot = Vector3(-0.55, 0.0, 0.0)
			upleg_l_rot = Vector3(-0.48, 0.0, 0.03)
			upleg_r_rot = Vector3(-0.42, 0.0, -0.03)
			leg_l_rot = Vector3(0.88, 0.0, 0.0)
			leg_r_rot = Vector3(0.82, 0.0, 0.0)
			foot_l_rot = Vector3(-0.34, 0.0, 0.0)
			foot_r_rot = Vector3(-0.30, 0.0, 0.0)

		"jump", "air", "fall":
			var is_falling: bool = (state == "fall") or (vertical_velocity < -0.9)
			if is_falling:
				hips_offset = Vector3(0.0, 0.02, 0.0)
				hips_rot = Vector3(0.06, 0.0, turn_bank * 0.4)
				spine_rot = Vector3(0.05, 0.0, 0.0)
				spine1_rot = Vector3(0.05, 0.0, 0.0)
				head_rot = Vector3(0.10, look_turn_yaw * 0.5, 0.0)
				arm_l_rot = Vector3(-0.48, 0.0, arm_adduct_l + 0.42)
				arm_r_rot = Vector3(-0.48, 0.0, arm_adduct_r - 0.42)
				forearm_l_rot = Vector3(-0.62, 0.0, 0.0)
				forearm_r_rot = Vector3(-0.62, 0.0, 0.0)
				upleg_l_rot = Vector3(-0.28, 0.0, 0.05)
				upleg_r_rot = Vector3(-0.14, 0.0, -0.05)
				leg_l_rot = Vector3(0.42, 0.0, 0.0)
				leg_r_rot = Vector3(0.28, 0.0, 0.0)
				foot_l_rot = Vector3(0.20, 0.0, 0.0)
				foot_r_rot = Vector3(0.16, 0.0, 0.0)
			else:
				hips_offset = Vector3(0.0, 0.06, 0.0)
				hips_rot = Vector3(-0.08, 0.0, turn_bank * 0.4)
				spine_rot = Vector3(0.08, 0.0, 0.0)
				spine1_rot = Vector3(0.06, 0.0, 0.0)
				head_rot = Vector3(-0.08, look_turn_yaw * 0.5, 0.0)
				arm_l_rot = Vector3(-0.85, 0.0, arm_adduct_l + 0.28)
				arm_r_rot = Vector3(-0.65, 0.0, arm_adduct_r - 0.28)
				forearm_l_rot = Vector3(-0.88, 0.0, 0.0)
				forearm_r_rot = Vector3(-0.78, 0.0, 0.0)
				upleg_l_rot = Vector3(-0.76, 0.0, 0.04)
				upleg_r_rot = Vector3(0.18, 0.0, -0.04)
				leg_l_rot = Vector3(1.05, 0.0, 0.0)
				leg_r_rot = Vector3(0.45, 0.0, 0.0)
				foot_l_rot = Vector3(0.22, 0.0, 0.0)
				foot_r_rot = Vector3(0.30, 0.0, 0.0)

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


# -----------------------------------------------------------------------------
# Real-Time Secondary Hair Physics (3D Damped Spring-Mass + ShaderMaterial)
# -----------------------------------------------------------------------------
func _setup_hair_physics_shader(root: Node) -> void:
	_hair_mesh = null
	_hair_shader_mat = null
	if root == null:
		return

	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	for node: Node in meshes:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if not mi.name.to_lower().contains("hair"):
			continue

		_hair_mesh = mi
		# Surface 0 is Freya's long flowing Hair strands; Surface 1 is scalp Cap (stays pinned)
		var surf_idx: int = 0
		if mi.mesh.get_surface_count() <= 0:
			continue

		# Compute exact vertex Y bounds from crown to tips
		var arrays: Array = mi.mesh.surface_get_arrays(surf_idx)
		if arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if verts.size() > 0:
				var min_y: float = 1e9
				var max_y: float = -1e9
				for v: Vector3 in verts:
					min_y = minf(min_y, v.y)
					max_y = maxf(max_y, v.y)
				if max_y > min_y + 0.05:
					_hair_root_y_rest = max_y - 0.01
					_hair_length = max_y - min_y

		var src_mat: Material = mi.get_surface_override_material(surf_idx)
		if src_mat == null:
			src_mat = mi.mesh.surface_get_material(surf_idx)

		var shader := Shader.new()
		shader.code = HAIR_PHYSICS_SHADER_CODE
		var smat := ShaderMaterial.new()
		smat.shader = shader

		if src_mat is BaseMaterial3D:
			var bm: BaseMaterial3D = src_mat as BaseMaterial3D
			smat.set_shader_parameter("u_albedo_color", bm.albedo_color)
			smat.set_shader_parameter("u_has_albedo_tex", bm.albedo_texture != null)
			if bm.albedo_texture != null:
				smat.set_shader_parameter("u_albedo_tex", bm.albedo_texture)
			smat.set_shader_parameter("u_has_normal_tex", bm.normal_texture != null)
			if bm.normal_texture != null:
				smat.set_shader_parameter("u_normal_tex", bm.normal_texture)
			smat.set_shader_parameter("u_roughness", clampf(bm.roughness, 0.65, 0.88))
			smat.set_shader_parameter("u_alpha_scissor", clampf(bm.alpha_scissor_threshold, 0.25, 0.50))
		else:
			smat.set_shader_parameter("u_has_albedo_tex", false)
			smat.set_shader_parameter("u_has_normal_tex", false)

		smat.set_shader_parameter("u_head_root_y", _hair_root_y_rest)
		smat.set_shader_parameter("u_hair_len", _hair_length)
		smat.set_shader_parameter("u_hair_offset", Vector3.ZERO)
		smat.set_shader_parameter("u_hair_sway", Vector3.ZERO)
		smat.set_shader_parameter("u_wind_time", 0.0)
		smat.set_shader_parameter("u_motion_energy", 0.0)

		mi.set_surface_override_material(surf_idx, smat)
		_hair_shader_mat = smat
		break


func _update_hair_physics(
	delta: float,
	state: String,
	planar_speed: float,
	vertical_velocity: float,
	_turn_rate: float,
	snap_immediately: bool
) -> void:
	if _hair_shader_mat == null:
		return

	var dt: float = clampf(delta, 0.0, 0.05)
	_hair_wind_time += dt

	# Compute Freya's local-space linear velocity (+Z = forward, +X = left, +Y = up)
	var local_vel: Vector3
	if _has_world_velocity_hint and is_inside_tree():
		local_vel = global_transform.basis.inverse() * _world_velocity_hint
	else:
		local_vel = Vector3(_strafe_dir * planar_speed, vertical_velocity, planar_speed)

	# Harare Highveld breeze (gentle ambient sway even during idle)
	var breeze_x: float = sin(_hair_wind_time * 0.95) * 0.012 + sin(_hair_wind_time * 2.1) * 0.005
	var breeze_z: float = -0.008 + cos(_hair_wind_time * 0.72) * 0.007

	# Footstep vertical bounce & stride hip-sway impulse
	var move_factor: float = clampf(_smoothed_speed / maxf(_current_sprint_speed, 5.0), 0.0, 1.0)
	var step_bounce_y: float = 0.0
	var step_sway_x: float = 0.0
	if state in ["walk", "jog", "run", "crouch_walk"] and _smoothed_speed > 0.15:
		step_bounce_y = -cos(_stride_phase * 2.0) * (0.018 + 0.036 * move_factor)
		step_sway_x = sin(_stride_phase) * (0.014 + 0.024 * move_factor)

	# Punch torso-twist hair equilibrium pull during active strike
	var punch_pull := Vector3.ZERO
	var punch_energy: float = 0.0
	if _punch_active:
		var pw: float = _compute_punch_blend_weight()
		var p_sign: float = 1.0 if _punch_clip == &"punch_right" else -1.0
		punch_pull = Vector3(p_sign * 0.055 * pw, 0.018 * pw, -0.055 * pw)
		punch_energy = 0.75 * pw

	# Target equilibrium displacement in local space
	var target_offset := Vector3(
		clampf(-local_vel.x * 0.024 - _smoothed_turn_rate * 0.032 + step_sway_x + breeze_x + punch_pull.x, -0.18, 0.18),
		clampf(-local_vel.y * 0.018 + absf(local_vel.z) * 0.012 + step_bounce_y - _land_impact_strength * 0.045 + punch_pull.y, -0.10, 0.14),
		clampf(-local_vel.z * 0.034 + breeze_z + punch_pull.z, -0.22, 0.10)
	)

	if snap_immediately or dt <= 0.0:
		_hair_pos = target_offset
		_hair_vel = Vector3.ZERO
		_hair_sway_pos = Vector3.ZERO
		_hair_sway_vel = Vector3.ZERO
	else:
		# Primary damped spring-mass (hair body)
		var stiffness: float = 30.0
		var damping: float = 6.4
		var force: Vector3 = (target_offset - _hair_pos) * stiffness - _hair_vel * damping
		_hair_vel += force * dt
		_hair_pos += _hair_vel * dt
		if _hair_pos.length() > 0.24:
			_hair_pos = _hair_pos.normalized() * 0.24
			_hair_vel *= 0.6

		# Secondary tip-whip spring (lags primary hair body for organic follow-through)
		var tip_target: Vector3 = (_hair_pos - target_offset) * 0.65 + Vector3(
			-_smoothed_turn_rate * 0.016 + punch_pull.x * 0.85,
			step_bounce_y * 0.6 + punch_pull.y * 0.5,
			-absf(local_vel.z) * 0.008 + punch_pull.z * 0.75
		)
		var tip_force: Vector3 = (tip_target - _hair_sway_pos) * 44.0 - _hair_sway_vel * 5.2
		_hair_sway_vel += tip_force * dt
		_hair_sway_pos += _hair_sway_vel * dt
		if _hair_sway_pos.length() > 0.14:
			_hair_sway_pos = _hair_sway_pos.normalized() * 0.14
			_hair_sway_vel *= 0.6

	_hair_motion_energy = clampf(
		maxf(move_factor + absf(_smoothed_turn_rate) * 0.18 + absf(vertical_velocity) * 0.10, punch_energy),
		0.0,
		1.0
	)

	# Keep crown anchor synced to Freya's live head bone Y (works in crouch/slide/jump/punch!)
	var live_root_y: float = _hair_root_y_rest
	var head_idx: int = _bone_map.get("head", -1)
	if is_instance_valid(_skeleton) and head_idx >= 0:
		var head_pos: Vector3 = _skeleton.get_bone_global_pose(head_idx).origin
		if head_pos.y > 0.35:
			live_root_y = head_pos.y + 0.155

	_hair_shader_mat.set_shader_parameter("u_head_root_y", live_root_y)
	_hair_shader_mat.set_shader_parameter("u_hair_offset", _hair_pos)
	_hair_shader_mat.set_shader_parameter("u_hair_sway", _hair_sway_pos)
	_hair_shader_mat.set_shader_parameter("u_wind_time", _hair_wind_time)
	_hair_shader_mat.set_shader_parameter("u_motion_energy", _hair_motion_energy)


# -----------------------------------------------------------------------------
# Bone Caching & Unified Freya Locomotion AnimationLibrary Loading
# -----------------------------------------------------------------------------
func _cache_skeleton_bones(skeleton: Skeleton3D) -> void:
	_bone_map.clear()
	_bone_rest_q.clear()
	_bone_global_rest_q.clear()
	_bone_rest_pos.clear()
	_bone_pose_cache.clear()
	_skeleton_is_rigify = false
	_skeleton_is_arp = false
	_rest_arm_adduct_l = -0.56
	_rest_arm_adduct_r = 0.56
	_forearm_hinge_axis_l = Vector3.LEFT
	_forearm_hinge_axis_r = Vector3.LEFT

	if not is_instance_valid(skeleton):
		return

	# Cache rest transforms for ALL bones (including all finger & twist bones!)
	var bone_count: int = skeleton.get_bone_count()
	for idx: int in range(bone_count):
		var bname: String = skeleton.get_bone_name(idx)
		if bname.begins_with("DEF-"):
			_skeleton_is_rigify = true
		if bname == "root.x" or bname == "arm_stretch.l" or bname == "thigh_stretch.l":
			_skeleton_is_arp = true
		var rest_xf: Transform3D = skeleton.get_bone_rest(idx)
		var grest_xf: Transform3D = skeleton.get_bone_global_rest(idx)
		var rest_q: Quaternion = rest_xf.basis.get_rotation_quaternion().normalized()
		_bone_rest_q[idx] = rest_q
		_bone_global_rest_q[idx] = grest_xf.basis.get_rotation_quaternion().normalized()
		_bone_rest_pos[idx] = rest_xf.origin
		_bone_pose_cache[idx] = rest_q

	# Resolve Auto-Rig Pro (ARP) exact bone aliases first when detected
	if _skeleton_is_arp:
		for key: String in ARP_BONE_ALIASES.keys():
			var arp_name: String = String(ARP_BONE_ALIASES[key])
			var idx: int = skeleton.find_bone(arp_name)
			if idx >= 0:
				_bone_map[key] = idx

	# Resolve canonical humanoid keys for any unmapped bones (Rigify / Mixamo / generic)
	for key: String in BONE_CANDIDATES.keys():
		if _bone_map.has(key):
			continue
		var candidates: Array = BONE_CANDIDATES[key]
		for cand: Variant in candidates:
			var idx: int = skeleton.find_bone(String(cand))
			if idx >= 0:
				_bone_map[key] = idx
				break

	# Auto-calibrate arm adduction & forearm hinge axis from actual rest-pose geometry
	# so T-pose or A-pose ARP/humanoid rigs always lower arms naturally at their sides!
	_calibrate_arm_rest_axes(skeleton)

	var hips_idx: int = _bone_map.get("hips", -1)
	if hips_idx >= 0:
		_hips_pos_cache = _bone_rest_pos.get(hips_idx, Vector3.ZERO)


func _calibrate_arm_rest_axes(skeleton: Skeleton3D) -> void:
	if not is_instance_valid(skeleton):
		return
	var arm_l_idx: int = _bone_map.get("arm_l", -1)
	var fore_l_idx: int = _bone_map.get("forearm_l", -1)
	if arm_l_idx >= 0 and fore_l_idx >= 0:
		var v_l: Vector3 = skeleton.get_bone_global_rest(fore_l_idx).origin - skeleton.get_bone_global_rest(arm_l_idx).origin
		if v_l.length_squared() > 1e-6:
			var dir_l: Vector3 = v_l.normalized()
			var angle_from_down_l: float = atan2(absf(dir_l.x), -dir_l.y)
			var sign_l: float = -1.0 if dir_l.x >= 0.0 else 1.0
			_rest_arm_adduct_l = sign_l * clampf(angle_from_down_l - 0.19, 0.0, 1.48)
			var h_l: Vector3 = dir_l.cross(Vector3.BACK)
			if h_l.length_squared() > 1e-6:
				_forearm_hinge_axis_l = h_l.normalized()
	elif _skeleton_is_arp:
		_rest_arm_adduct_l = -1.28

	var arm_r_idx: int = _bone_map.get("arm_r", -1)
	var fore_r_idx: int = _bone_map.get("forearm_r", -1)
	if arm_r_idx >= 0 and fore_r_idx >= 0:
		var v_r: Vector3 = skeleton.get_bone_global_rest(fore_r_idx).origin - skeleton.get_bone_global_rest(arm_r_idx).origin
		if v_r.length_squared() > 1e-6:
			var dir_r: Vector3 = v_r.normalized()
			var angle_from_down_r: float = atan2(absf(dir_r.x), -dir_r.y)
			var sign_r: float = -1.0 if dir_r.x >= 0.0 else 1.0
			_rest_arm_adduct_r = sign_r * clampf(angle_from_down_r - 0.19, 0.0, 1.48)
			var h_r: Vector3 = dir_r.cross(Vector3.BACK)
			if h_r.length_squared() > 1e-6:
				_forearm_hinge_axis_r = h_r.normalized()
	elif _skeleton_is_arp:
		_rest_arm_adduct_r = 1.28


func _setup_arp_character_animator(model: Node3D, skeleton: Skeleton3D) -> bool:
	_arp_animator = null
	if not is_instance_valid(model) or not is_instance_valid(skeleton):
		return false
	var arp_script: Script = ResourceLoader.load(ARP_ANIMATOR_SCRIPT_PATH) as Script
	if arp_script == null:
		return false
	var anim_node: Node = arp_script.new() as Node
	if anim_node == null:
		return false
	anim_node.name = "V5ARPCharacterAnimator"
	_visual_carrier.add_child(anim_node)
	if anim_node.has_method("bind_skeleton") and bool(anim_node.call("bind_skeleton", skeleton, true, model)):
		_arp_animator = anim_node
		return true
	anim_node.queue_free()
	return false


func _setup_freya_locomotion_library(model: Node3D, skeleton: Skeleton3D) -> bool:
	if not ResourceLoader.exists(FREYA_LOCO_LIB_PATH) and not FileAccess.file_exists(ProjectSettings.globalize_path(FREYA_LOCO_LIB_PATH)):
		push_warning("V5AnimationDriver: Missing %s." % FREYA_LOCO_LIB_PATH)
		return false

	var anim_lib: AnimationLibrary = ResourceLoader.load(FREYA_LOCO_LIB_PATH, "AnimationLibrary") as AnimationLibrary
	if anim_lib == null:
		push_warning("V5AnimationDriver: Failed to load AnimationLibrary from %s." % FREYA_LOCO_LIB_PATH)
		return false

	_anim_player = AnimationPlayer.new()
	_anim_player.name = "FreyaLocomotionPlayer"
	_anim_player.root_node = NodePath("..")
	model.add_child(_anim_player)

	_clip_lib = FreyaClipLibrary.new()
	if not _clip_lib.configure(_anim_player, anim_lib, model, skeleton):
		_clip_lib = null
		return false

	_clip_lib.sync_player_state(&"idle", 0.0)
	return true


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
# Asset Discovery & GLB Instantiation Helpers
# -----------------------------------------------------------------------------
func _scan_available_characters() -> void:
	_available_ids.clear()
	for entry: Dictionary in CHARACTER_ROSTER:
		var resolved: String = _resolve_first_existing_path(entry.get("paths", []))
		if not resolved.is_empty():
			_available_ids.append(String(entry.get("id", "freya")))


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


func _instantiate_glb(path_or_res: String) -> Node3D:
	if path_or_res.begins_with("res://") and ResourceLoader.exists(path_or_res, "PackedScene"):
		var packed: PackedScene = ResourceLoader.load(path_or_res, "PackedScene") as PackedScene
		if packed != null:
			var inst: Node3D = packed.instantiate() as Node3D
			if inst != null:
				return inst

	var abs_path: String = ProjectSettings.globalize_path(path_or_res) if path_or_res.begins_with("res://") else path_or_res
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
	_clip_lib = null
	_arp_animator = null
	_anim_player = null
	_skeleton = null
	_model_root = null
	_hair_mesh = null
	_hair_shader_mat = null
	_bone_map.clear()
	_bone_rest_q.clear()
	_bone_global_rest_q.clear()
	_bone_rest_pos.clear()
	_bone_pose_cache.clear()
	if is_instance_valid(_visual_carrier):
		_visual_carrier.visible = false
		if _visual_carrier.get_parent() == self:
			remove_child(_visual_carrier)
		_visual_carrier.queue_free()
	_visual_carrier = null
