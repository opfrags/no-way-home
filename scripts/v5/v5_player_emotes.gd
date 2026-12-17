class_name V5PlayerEmotes
extends Node
## =============================================================================
## Wave 4 Agent 6 — Protagonist Emotes & Street Stances Engineer
## "No Way Home" (Godot 4.3, Harare, Zimbabwe)
## -----------------------------------------------------------------------------
## Expressive Harare CBD streetwear poses & greetings built for Photo Mode and
## street roleplay, integrating seamlessly with V5PlayerController and
## V5ARPCharacterAnimator:
##   - [1] Harare Greet  ("Mhoro!" warm high wave + friendly nod)
##   - [2] CBD Chill     (relaxed Harare streetwear contrapposto stance)
##   - [3] Check Phone   (casual smartphone glance with subtle thumb scroll)
##   - [4] Ready Stance  (athletic orthodox boxing / street guard)
##
## Features:
##   - Character-root anatomical FK solver calibrated directly from Skeleton3D
##     rest transforms (zero T-pose, zero twisted elbows on 68-bone ARP rigs
##     and Mixamo/humanoid rigs alike).
##   - Frame-rate independent blending on top of V5ARPCharacterAnimator with
##     physics-frame base-pose snapshotting (zero double-blending at high FPS).
##   - Instant WASD / locomotion auto-cancel during normal gameplay, while
##     preserving poses (and allowing live [1]-[4] pose swaps) inside Photo Mode.
##   - Sleek 2.0-second dark-glass Harare gold emote toast notification.
## =============================================================================

signal emote_started(emote_id: String, display_name: String)
signal emote_ended(emote_id: String, reason: String)

const EMOTE_HARARE_GREET: String = "harare_greet"
const EMOTE_CBD_CHILL: String = "cbd_chill"
const EMOTE_CHECK_PHONE: String = "check_phone"
const EMOTE_READY_STANCE: String = "ready_stance"

const EMOTE_BLEND_IN_TIME: float = 0.22
const EMOTE_BLEND_OUT_TIME: float = 0.18
const EMOTE_CROSSFADE_TAU: float = 0.085
const GREET_ONESHOT_DURATION: float = 3.20

const TOAST_LAYER_ORDER: int = 96
const TOAST_TOTAL_DURATION: float = 2.00
const TOAST_FADE_IN: float = 0.14
const TOAST_FADE_OUT: float = 0.30

## Canonical ARP + Mixamo bone candidates (matches V5ARPCharacterAnimator).
const BONE_CANDIDATES: Dictionary = {
	"hips": ["root.x", "Hips", "pelvis"],
	"spine": ["spine_01.x", "Spine"],
	"spine1": ["spine_02.x", "Spine1"],
	"spine2": ["spine_03.x", "Spine2", "Chest"],
	"neck": ["neck.x", "Neck"],
	"head": ["head.x", "Head"],
	"shoulder_l": ["shoulder.l", "LeftShoulder"],
	"shoulder_r": ["shoulder.r", "RightShoulder"],
	"arm_twist_offset_l": ["c_arm_twist_offset.l"],
	"arm_twist_offset_r": ["c_arm_twist_offset.r"],
	"arm_stretch_l": ["arm_stretch.l", "LeftArm"],
	"arm_stretch_r": ["arm_stretch.r", "RightArm"],
	"arm_twist_l": ["arm_twist.l"],
	"arm_twist_r": ["arm_twist.r"],
	"forearm_l": ["forearm_stretch.l", "LeftForeArm"],
	"forearm_r": ["forearm_stretch.r", "RightForeArm"],
	"forearm_twist_l": ["forearm_twist.l"],
	"forearm_twist_r": ["forearm_twist.r"],
	"hand_l": ["hand.l", "LeftHand"],
	"hand_r": ["hand.r", "RightHand"],
	"thigh_stretch_l": ["thigh_stretch.l", "LeftUpLeg"],
	"thigh_stretch_r": ["thigh_stretch.r", "RightUpLeg"],
	"thigh_twist_l": ["thigh_twist.l"],
	"thigh_twist_r": ["thigh_twist.r"],
	"leg_l": ["leg_stretch.l", "LeftLeg"],
	"leg_r": ["leg_stretch.r", "RightLeg"],
	"leg_twist_l": ["leg_twist.l"],
	"leg_twist_r": ["leg_twist.r"],
	"foot_l": ["foot.l", "LeftFoot"],
	"foot_r": ["foot.r", "RightFoot"],
	"toe_l": ["toes_01.l", "LeftToeBase"],
	"toe_r": ["toes_01.r", "RightToeBase"],
}

const EMOTE_DEFINITIONS: Dictionary = {
	EMOTE_HARARE_GREET: {
		"key": "1",
		"name": "Harare Greet",
		"toast": "[1]  Harare Greet — \"Mhoro!\"",
		"loop": false,
		"duration": GREET_ONESHOT_DURATION,
	},
	EMOTE_CBD_CHILL: {
		"key": "2",
		"name": "CBD Chill",
		"toast": "[2]  CBD Chill",
		"loop": true,
		"duration": 0.0,
	},
	EMOTE_CHECK_PHONE: {
		"key": "3",
		"name": "Check Phone",
		"toast": "[3]  Check Phone",
		"loop": true,
		"duration": 0.0,
	},
	EMOTE_READY_STANCE: {
		"key": "4",
		"name": "Ready Stance",
		"toast": "[4]  Ready Stance",
		"loop": true,
		"duration": 0.0,
	},
}

var _player: Node3D = null
var _animation_driver: Node = null
var _arp_animator: Node = null
var _skeleton: Skeleton3D = null
var _model_root: Node3D = null
var _is_bound: bool = false

# Character-root space calibration (mirrors V5ARPCharacterAnimator)
var _skel_to_char: Transform3D = Transform3D.IDENTITY
var _char_to_skel: Transform3D = Transform3D.IDENTITY
var _bones: Dictionary = {}
var _finger_bones_l: Array[int] = []
var _finger_bones_r: Array[int] = []
var _finger_rest_q: Dictionary = {}
var _crest: Dictionary = {}
var _lrest_q: Dictionary = {}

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
var _clavicle_drop_l: float = -0.26
var _clavicle_drop_r: float = 0.26
var _rest_foot_y: float = 0.11
var _char_height_scale: float = 1.0

# Emote runtime state
var _active_emote_id: String = ""
var _display_emote_id: String = ""
var _emote_time: float = 0.0
var _blend_weight: float = 0.0
var _target_weight: float = 0.0

# Smoothed emote pose in character-root space for smooth cross-fades between emotes
var _emote_smooth_pos: Dictionary = {}
var _emote_smooth_rot: Dictionary = {}
var _emote_smooth_curl_l: float = 0.22
var _emote_smooth_curl_r: float = 0.22

# Physics-frame base pose snapshot (prevents double-blending at >60 FPS)
var _last_captured_physics_frame: int = -1
var _base_local_pos: Dictionary = {}
var _base_local_rot: Dictionary = {}
var _base_finger_rot: Dictionary = {}

# Optional handheld smartphone prop for Check Phone emote
var _phone_prop: Node3D = null

# Toast UI
var _toast_layer: CanvasLayer = null
var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 50
	_ensure_toast_ui()
	if _player != null and is_instance_valid(_player) and not _is_bound:
		rebind_skeleton()


func _exit_tree() -> void:
	_disconnect_player_signals()
	_cleanup_phone_prop()
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
		_toast_tween = null


# =============================================================================
# Public API
# =============================================================================

## Binds the emote system to the playable V5PlayerController / Node3D protagonist.
func setup(p_player: Node3D) -> void:
	_disconnect_player_signals()
	_cleanup_phone_prop()
	_player = p_player
	_animation_driver = null
	_arp_animator = null
	_skeleton = null
	_model_root = null
	_is_bound = false
	_active_emote_id = ""
	_display_emote_id = ""
	_blend_weight = 0.0
	_target_weight = 0.0
	_emote_time = 0.0
	_last_captured_physics_frame = -1

	_ensure_toast_ui()

	if _player != null and is_instance_valid(_player):
		_connect_player_signals()
		rebind_skeleton()


## Triggers one of the 4 emotes by ID ("harare_greet", "cbd_chill", "check_phone", "ready_stance").
## Pressing the same emote again toggles it off cleanly.
func play_emote(emote_id: String) -> bool:
	if not EMOTE_DEFINITIONS.has(emote_id):
		return false
	if _player == null or not is_instance_valid(_player):
		return false
	if _is_dialogue_blocking():
		return false
	if _is_player_blocked_from_emote():
		return false

	# Toggle off if already playing this exact emote
	if _active_emote_id == emote_id and _target_weight > 0.5:
		cancel_emote("toggle")
		return false

	if not _is_bound or not is_instance_valid(_skeleton):
		rebind_skeleton()
	if not _is_bound:
		return false

	var switching_from_active: bool = not _active_emote_id.is_empty() and _blend_weight > 0.05
	if not switching_from_active:
		_emote_smooth_pos.clear()
		_emote_smooth_rot.clear()

	_active_emote_id = emote_id
	_display_emote_id = emote_id
	_emote_time = 0.0
	_target_weight = 1.0

	var def: Dictionary = EMOTE_DEFINITIONS[emote_id]
	var disp_name: String = String(def.get("name", emote_id))
	var toast_text: String = String(def.get("toast", disp_name))
	_show_toast(toast_text)
	emote_started.emit(emote_id, disp_name)
	return true


## Smoothly cancels the currently active emote and returns control to locomotion/idle.
func cancel_emote(reason: String = "manual") -> void:
	if _active_emote_id.is_empty() and _target_weight <= 0.0:
		return
	var prev_id: String = _active_emote_id
	_active_emote_id = ""
	_target_weight = 0.0
	if not prev_id.is_empty():
		emote_ended.emit(prev_id, reason)


func is_emote_active() -> bool:
	return not _active_emote_id.is_empty() and _target_weight > 0.5


func get_active_emote_id() -> String:
	return _active_emote_id


func get_emote_catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for eid: String in [EMOTE_HARARE_GREET, EMOTE_CBD_CHILL, EMOTE_CHECK_PHONE, EMOTE_READY_STANCE]:
		var def: Dictionary = EMOTE_DEFINITIONS[eid]
		out.append({
			"id": eid,
			"key": String(def["key"]),
			"name": String(def["name"]),
			"loop": bool(def["loop"]),
		})
	return out


## Re-resolves V5AnimationDriver, V5ARPCharacterAnimator, and Skeleton3D (safe after character swaps).
func rebind_skeleton() -> bool:
	_is_bound = false
	_skeleton = null
	_model_root = null
	_arp_animator = null
	_bones.clear()
	_finger_bones_l.clear()
	_finger_bones_r.clear()
	_finger_rest_q.clear()
	_crest.clear()
	_lrest_q.clear()
	_emote_smooth_pos.clear()
	_emote_smooth_rot.clear()
	_base_local_pos.clear()
	_base_local_rot.clear()
	_base_finger_rot.clear()
	_last_captured_physics_frame = -1
	_cleanup_phone_prop()

	if _player == null or not is_instance_valid(_player):
		return false

	# Locate V5AnimationDriver
	if _player.has_method("get_animation_driver"):
		_animation_driver = _player.call("get_animation_driver") as Node
	if _animation_driver == null:
		_animation_driver = _player.get_node_or_null("AnimationDriver")

	# Locate V5ARPCharacterAnimator & Skeleton3D
	if _animation_driver != null and is_instance_valid(_animation_driver):
		_arp_animator = _animation_driver.get_node_or_null("V5ARPCharacterAnimator")
		if _animation_driver.has_method("get_skeleton"):
			_skeleton = _animation_driver.call("get_skeleton") as Skeleton3D
		if _animation_driver.has_method("get_character_visual"):
			_model_root = _animation_driver.call("get_character_visual") as Node3D

	if _arp_animator == null:
		var anims: Array[Node] = _player.find_children("*", "V5ARPCharacterAnimator", true, false)
		if not anims.is_empty():
			_arp_animator = anims[0]

	if _skeleton == null and _arp_animator != null and _arp_animator.has_method("get_skeleton"):
		_skeleton = _arp_animator.call("get_skeleton") as Skeleton3D

	if _skeleton == null:
		var skels: Array[Node] = _player.find_children("*", "Skeleton3D", true, false)
		if not skels.is_empty():
			_skeleton = skels[0] as Skeleton3D

	if _skeleton == null or not is_instance_valid(_skeleton):
		return false

	_calibrate_skeleton(_skeleton, _model_root)
	return _is_bound


# =============================================================================
# Input & Frame Loop
# =============================================================================

func _unhandled_input(event: InputEvent) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if _is_text_input_focused():
		return

	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if not key_ev.pressed or key_ev.echo:
			return
		# Ignore modified shortcuts (Ctrl+1, Alt+1, etc.)
		if key_ev.ctrl_pressed or key_ev.alt_pressed or key_ev.meta_pressed:
			return

		var kc: Key = key_ev.keycode
		var pkc: Key = key_ev.physical_keycode
		var emote_id: String = ""
		if kc == KEY_1 or pkc == KEY_1:
			emote_id = EMOTE_HARARE_GREET
		elif kc == KEY_2 or pkc == KEY_2:
			emote_id = EMOTE_CBD_CHILL
		elif kc == KEY_3 or pkc == KEY_3:
			emote_id = EMOTE_CHECK_PHONE
		elif kc == KEY_4 or pkc == KEY_4:
			emote_id = EMOTE_READY_STANCE

		if not emote_id.is_empty():
			play_emote(emote_id)
			_consume_input()
			return


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return

	# Check if active skeleton changed (e.g., character swap via [C] or [Tab])
	if _animation_driver != null and is_instance_valid(_animation_driver) and _animation_driver.has_method("get_skeleton"):
		var cur_skel: Skeleton3D = _animation_driver.call("get_skeleton") as Skeleton3D
		if cur_skel != null and cur_skel != _skeleton:
			rebind_skeleton()

	var dt: float = clampf(delta, 0.0, 0.1)

	# Auto-cancel immediately on WASD / movement / combat / vehicle / dialogue
	if not _active_emote_id.is_empty():
		var cancel_reason: String = _check_auto_cancel_reason()
		if not cancel_reason.is_empty():
			cancel_emote(cancel_reason)

	# Advance emote timer & handle one-shot completion (e.g., Harare Greet)
	if not _active_emote_id.is_empty():
		_emote_time += dt
		var def: Dictionary = EMOTE_DEFINITIONS.get(_active_emote_id, {})
		var is_loop: bool = bool(def.get("loop", true))
		var dur: float = float(def.get("duration", 0.0))
		# In Photo Mode, keep one-shot emotes gently looping so the player can frame the shot!
		if not is_loop and dur > 0.0 and _emote_time >= dur and not _is_photo_mode_active():
			cancel_emote("completed")
	elif _blend_weight > 0.001:
		_emote_time += dt

	# Smooth blend weight in/out
	if _target_weight > _blend_weight:
		_blend_weight = minf(_target_weight, _blend_weight + dt / maxf(EMOTE_BLEND_IN_TIME, 0.05))
	elif _target_weight < _blend_weight:
		_blend_weight = maxf(_target_weight, _blend_weight - dt / maxf(EMOTE_BLEND_OUT_TIME, 0.05))

	if _blend_weight <= 0.001:
		_blend_weight = 0.0
		_display_emote_id = ""
		_set_phone_prop_visible(false)
		return

	if not _is_bound or not is_instance_valid(_skeleton) or _display_emote_id.is_empty():
		_set_phone_prop_visible(false)
		return

	# Apply expressive emote overlay on top of V5ARPCharacterAnimator's current frame pose
	var smooth_w: float = _blend_weight * _blend_weight * (3.0 - 2.0 * _blend_weight)
	var pose: Dictionary = _evaluate_emote_pose(_display_emote_id, _emote_time)
	var cross_alpha: float = clampf(1.0 - exp(-dt / EMOTE_CROSSFADE_TAU), 0.0, 1.0)
	_apply_emote_overlay(pose, smooth_w, cross_alpha)
	_update_phone_prop(smooth_w)


# =============================================================================
# Auto-Cancel & State Guards
# =============================================================================

func _check_auto_cancel_reason() -> String:
	if _is_dialogue_blocking():
		return "dialogue"

	if _player.has_method("is_driving") and bool(_player.call("is_driving")):
		return "vehicle"
	if _player.has_method("is_punching") and bool(_player.call("is_punching")):
		return "punch"
	if _player.has_method("is_sliding") and bool(_player.call("is_sliding")):
		return "slide"
	if _player.has_method("is_crouching") and bool(_player.call("is_crouching")):
		return "crouch"
	if _player.has_method("is_rolling") and bool(_player.call("is_rolling")):
		return "roll"

	# When Photo Mode is active, WASD flies the Photo Mode camera — preserve the pose!
	if _is_photo_mode_active():
		return ""

	# Normal gameplay: instant cancel the moment WASD or movement/jump keys are pressed
	if _is_wasd_or_move_pressed():
		return "movement_input"

	if _player is CharacterBody3D:
		var body: CharacterBody3D = _player as CharacterBody3D
		if not body.is_on_floor():
			return "airborne"
		var horiz_speed: float = Vector2(body.velocity.x, body.velocity.z).length()
		if horiz_speed > 0.25:
			return "velocity"

	return ""


func _is_player_blocked_from_emote() -> bool:
	if _player.has_method("is_driving") and bool(_player.call("is_driving")):
		return true
	if _player.has_method("is_sliding") and bool(_player.call("is_sliding")):
		return true
	if _player.has_method("is_rolling") and bool(_player.call("is_rolling")):
		return true
	if _player.has_method("is_punching") and bool(_player.call("is_punching")):
		return true
	if _player is CharacterBody3D and not (_player as CharacterBody3D).is_on_floor():
		return true
	return false


func _is_wasd_or_move_pressed() -> bool:
	if (
		Input.is_physical_key_pressed(KEY_W)
		or Input.is_physical_key_pressed(KEY_A)
		or Input.is_physical_key_pressed(KEY_S)
		or Input.is_physical_key_pressed(KEY_D)
		or Input.is_physical_key_pressed(KEY_SPACE)
	):
		return true

	for act: String in ["move_forward", "move_back", "move_left", "move_right", "ui_up", "ui_down", "ui_left", "ui_right", "jump"]:
		if InputMap.has_action(act) and Input.is_action_pressed(act):
			return true

	return false


func _is_dialogue_blocking() -> bool:
	if _player != null and is_instance_valid(_player):
		if _player.has_method("get_is_dialogue_open"):
			return bool(_player.call("get_is_dialogue_open"))
	return false


func _is_photo_mode_active() -> bool:
	if _player != null and is_instance_valid(_player):
		# Photo Mode locks V5PlayerController input while keeping dialogue closed
		if _player.has_method("is_input_locked") and bool(_player.call("is_input_locked")):
			if not _is_dialogue_blocking():
				return true
	return false


func _is_text_input_focused() -> bool:
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var focused: Control = vp.gui_get_focus_owner()
	return focused is LineEdit or focused is TextEdit


func _consume_input() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


# =============================================================================
# Biomechanical Emote Pose Evaluators (Harare CBD Streetwear Poses)
# =============================================================================

func _evaluate_emote_pose(emote_id: String, t: float) -> Dictionary:
	var breath: float = sin(t * 2.0) * 0.014
	var p: Dictionary = {
		"hips_offset": Vector3.ZERO,
		"hips_rot": Vector3.ZERO,
		"spine_rot": Vector3.ZERO,
		"spine1_rot": Vector3.ZERO,
		"spine2_rot": Vector3(breath, 0.0, 0.0),
		"neck_rot": Vector3.ZERO,
		"head_rot": Vector3.ZERO,
		"shoulder_l_rot": Vector3(0.0, 0.0, _clavicle_drop_l),
		"shoulder_r_rot": Vector3(0.0, 0.0, _clavicle_drop_r),
		"arm_l_rot": Vector3(-0.04, 0.0, 0.0),
		"arm_r_rot": Vector3(-0.04, 0.0, 0.0),
		"elbow_l_bend": 0.18,
		"elbow_r_bend": 0.18,
		"forearm_l_twist": 0.0,
		"forearm_r_twist": 0.0,
		"hand_l_rot": Vector3.ZERO,
		"hand_r_rot": Vector3.ZERO,
		"thigh_l_rot": Vector3.ZERO,
		"thigh_r_rot": Vector3.ZERO,
		"knee_l_bend": 0.04,
		"knee_r_bend": 0.04,
		"foot_l_rot": Vector3.ZERO,
		"foot_r_rot": Vector3.ZERO,
		"toe_l_rot": Vector3.ZERO,
		"toe_r_rot": Vector3.ZERO,
		"finger_curl_l": 0.24,
		"finger_curl_r": 0.24,
	}

	match emote_id:
		EMOTE_HARARE_GREET:
			# [1] Harare Greet ("Mhoro!" warm high wave + friendly nod)
			var raise_env: float = clampf(t / 0.35, 0.0, 1.0)
			raise_env = raise_env * raise_env * (3.0 - 2.0 * raise_env)
			var wave: float = sin(t * 7.2) * raise_env
			var nod: float = sin(t * 3.1) * 0.075 * raise_env

			p["hips_offset"] = Vector3(0.024 * _char_height_scale, -0.008 * _char_height_scale, 0.0)
			p["hips_rot"] = Vector3(0.0, 0.08, -0.035)
			p["spine_rot"] = Vector3(-0.02, -0.03, 0.02)
			p["spine1_rot"] = Vector3(-0.03, -0.04, 0.02)
			p["spine2_rot"] = Vector3(-0.04 + breath, -0.05, 0.03)
			p["neck_rot"] = Vector3(0.02 + nod * 0.45, 0.04, -0.04)
			p["head_rot"] = Vector3(-0.04 + nod, 0.05, -0.07)

			# Right arm raised high in an energetic friendly "Mhoro!" wave
			p["shoulder_r_rot"] = Vector3(0.04, 0.0, _clavicle_drop_r - 0.36 * raise_env)
			p["arm_r_rot"] = Vector3(-2.12 * raise_env, -0.18 * raise_env, (-0.56 + wave * 0.14) * raise_env)
			p["elbow_r_bend"] = 0.20 + (0.68 + wave * 0.28) * raise_env
			p["forearm_r_twist"] = -0.34 * raise_env
			p["hand_r_rot"] = Vector3(0.06, 0.0, wave * 0.30)
			p["finger_curl_r"] = 0.05

			# Left hand relaxed near waist/hip
			p["shoulder_l_rot"] = Vector3(0.0, 0.0, _clavicle_drop_l - 0.03)
			p["arm_l_rot"] = Vector3(-0.08, 0.16, 0.15)
			p["elbow_l_bend"] = 0.46
			p["forearm_l_twist"] = 0.14
			p["finger_curl_l"] = 0.28

			# Grounded welcoming stance
			p["thigh_l_rot"] = Vector3(-0.04, 0.06, 0.05)
			p["knee_l_bend"] = 0.05
			p["thigh_r_rot"] = Vector3(0.05, -0.08, -0.06)
			p["knee_r_bend"] = 0.07

		EMOTE_CBD_CHILL:
			# [2] CBD Chill (relaxed Harare streetwear contrapposto stance)
			var sway: float = sin(t * 0.95)
			var look_drift: float = sin(t * 0.65) * 0.11

			p["hips_offset"] = Vector3((-0.036 + sway * 0.006) * _char_height_scale, -0.020 * _char_height_scale, 0.0)
			p["hips_rot"] = Vector3(-0.04, -0.19, 0.065)
			p["spine_rot"] = Vector3(-0.05, 0.08, -0.035)
			p["spine1_rot"] = Vector3(-0.04, 0.06, -0.025)
			p["spine2_rot"] = Vector3(-0.035 + breath, 0.05, -0.02)
			p["neck_rot"] = Vector3(0.02, 0.05 + look_drift * 0.4, 0.02)
			p["head_rot"] = Vector3(-0.04, 0.07 + look_drift, 0.045)

			# Left hand casually tucked at hip/pocket
			p["shoulder_l_rot"] = Vector3(0.02, 0.0, _clavicle_drop_l - 0.04)
			p["arm_l_rot"] = Vector3(0.10, 0.26, 0.22)
			p["elbow_l_bend"] = 0.88
			p["forearm_l_twist"] = 0.32
			p["hand_l_rot"] = Vector3(0.10, 0.0, -0.16)
			p["finger_curl_l"] = 0.34

			# Right arm relaxed across beltline with subtle streetwear sway
			p["shoulder_r_rot"] = Vector3(-0.02, 0.0, _clavicle_drop_r + 0.05)
			p["arm_r_rot"] = Vector3(-0.18 + sway * 0.02, -0.22, -0.13)
			p["elbow_r_bend"] = 0.56
			p["forearm_r_twist"] = -0.20
			p["hand_r_rot"] = Vector3(-0.06, 0.0, 0.06)
			p["finger_curl_r"] = 0.24

			# Streetwear contrapposto legs (weight on right, left leg stepped out)
			p["thigh_r_rot"] = Vector3(0.04, -0.08, -0.04)
			p["knee_r_bend"] = 0.04
			p["foot_r_rot"] = Vector3(-0.02, -0.06, 0.0)
			p["thigh_l_rot"] = Vector3(-0.17, 0.15, 0.10)
			p["knee_l_bend"] = 0.24
			p["foot_l_rot"] = Vector3(-0.09, 0.08, 0.0)

		EMOTE_CHECK_PHONE:
			# [3] Check Phone (casual smartphone glance with subtle thumb scroll)
			var glance_micro: float = sin(t * 1.45) * 0.025
			var thumb_scroll: float = sin(t * 3.8) * 0.045

			p["hips_offset"] = Vector3(0.016 * _char_height_scale, -0.012 * _char_height_scale, 0.0)
			p["hips_rot"] = Vector3(0.02, 0.06, -0.025)
			p["spine_rot"] = Vector3(0.03, -0.02, 0.01)
			p["spine1_rot"] = Vector3(0.05, -0.02, 0.01)
			p["spine2_rot"] = Vector3(0.07 + breath, -0.03, 0.0)
			p["neck_rot"] = Vector3(0.22, -0.04, 0.02)
			p["head_rot"] = Vector3(0.27 + glance_micro, -0.05, -0.03)

			# Right hand holding phone at chest height
			p["shoulder_r_rot"] = Vector3(0.06, 0.0, _clavicle_drop_r - 0.04)
			p["arm_r_rot"] = Vector3(-0.60, -0.34, -0.08)
			p["elbow_r_bend"] = 1.48
			p["forearm_r_twist"] = 0.62
			p["hand_r_rot"] = Vector3(-0.22 + thumb_scroll * 0.35, 0.10, 0.08)
			p["finger_curl_r"] = 0.54

			# Left hand casually raised near phone / subtle scroll gesture
			p["shoulder_l_rot"] = Vector3(0.04, 0.0, _clavicle_drop_l + 0.04)
			p["arm_l_rot"] = Vector3(-0.36, 0.30, 0.08)
			p["elbow_l_bend"] = 1.06 + thumb_scroll
			p["forearm_l_twist"] = -0.28
			p["hand_l_rot"] = Vector3(0.08, -0.08, -0.06)
			p["finger_curl_l"] = 0.36

			# Relaxed standing legs
			p["thigh_l_rot"] = Vector3(-0.05, 0.05, 0.05)
			p["knee_l_bend"] = 0.06
			p["thigh_r_rot"] = Vector3(0.04, -0.07, -0.05)
			p["knee_r_bend"] = 0.08

		EMOTE_READY_STANCE:
			# [4] Ready Stance (athletic orthodox boxing / street guard)
			var bounce: float = sin(t * 5.2)
			var bob_x: float = sin(t * 2.6) * 0.022

			p["hips_offset"] = Vector3(bob_x * _char_height_scale, (-0.105 + bounce * 0.015) * _char_height_scale, 0.0)
			p["hips_rot"] = Vector3(0.10, -0.44, 0.0)
			p["spine_rot"] = Vector3(0.08, -0.06, 0.0)
			p["spine1_rot"] = Vector3(0.08, -0.04, 0.0)
			p["spine2_rot"] = Vector3(0.06 + bounce * 0.018, -0.04, 0.0)
			p["neck_rot"] = Vector3(-0.08, 0.24, 0.0)
			p["head_rot"] = Vector3(0.11, 0.30, -0.04)

			# High boxing guard: lead left fist forward, rear right fist tight by jaw
			p["shoulder_l_rot"] = Vector3(0.14, 0.0, _clavicle_drop_l + 0.12)
			p["shoulder_r_rot"] = Vector3(0.10, 0.0, _clavicle_drop_r - 0.14)
			p["arm_l_rot"] = Vector3(-0.92 + bounce * 0.045, 0.34, 0.16)
			p["elbow_l_bend"] = 1.54 - bounce * 0.04
			p["forearm_l_twist"] = 0.24
			p["hand_l_rot"] = Vector3(0.06, 0.0, -0.08)
			p["finger_curl_l"] = 0.96

			p["arm_r_rot"] = Vector3(-0.78 - bounce * 0.035, -0.42, -0.14)
			p["elbow_r_bend"] = 1.78 + bounce * 0.03
			p["forearm_r_twist"] = -0.34
			p["hand_r_rot"] = Vector3(0.06, 0.0, 0.08)
			p["finger_curl_r"] = 0.96

			# Athletic split guard stance
			p["thigh_l_rot"] = Vector3(-0.42, 0.12, 0.12)
			p["knee_l_bend"] = 0.44 - bounce * 0.04
			p["foot_l_rot"] = Vector3(-0.04, 0.0, 0.0)
			p["thigh_r_rot"] = Vector3(0.28, -0.18, -0.14)
			p["knee_r_bend"] = 0.48 - bounce * 0.04
			p["foot_r_rot"] = Vector3(-0.18, 0.0, 0.0)

	return p


# =============================================================================
# Skeleton Calibration & Character-Root FK Overlay
# =============================================================================

func _calibrate_skeleton(skeleton: Skeleton3D, model_root: Node3D) -> void:
	_skel_to_char = _compute_skel_to_char_transform(skeleton, model_root)
	_char_to_skel = _skel_to_char.affine_inverse()

	var bcount: int = skeleton.get_bone_count()
	for idx: int in range(bcount):
		var gr: Transform3D = skeleton.get_bone_global_rest(idx)
		var lr: Transform3D = skeleton.get_bone_rest(idx)
		_crest[idx] = _skel_to_char * gr
		_lrest_q[idx] = lr.basis.get_rotation_quaternion().normalized()

		var low: String = skeleton.get_bone_name(idx).to_lower()
		if _is_finger_bone_name(low) and not low.contains("_end_"):
			if _is_left_bone(low):
				_finger_bones_l.append(idx)
				_finger_rest_q[idx] = _lrest_q[idx]
			elif _is_right_bone(low):
				_finger_bones_r.append(idx)
				_finger_rest_q[idx] = _lrest_q[idx]

	for key: String in BONE_CANDIDATES.keys():
		var cands: Array = BONE_CANDIDATES[key]
		var found: int = _find_bone(skeleton, cands)
		if found >= 0:
			_bones[key] = found

	if not _bones.has("hips"):
		_is_bound = false
		return

	var head_idx: int = int(_bones.get("head", -1))
	if head_idx >= 0 and _crest.has(head_idx):
		_char_height_scale = clampf((_crest[head_idx] as Transform3D).origin.y / 1.64, 0.72, 1.25)
	else:
		_char_height_scale = 1.0

	var foot_l: int = int(_bones.get("foot_l", -1))
	if foot_l >= 0 and _crest.has(foot_l):
		_rest_foot_y = (_crest[foot_l] as Transform3D).origin.y
	else:
		_rest_foot_y = 0.11

	# Proximal vs distal arm bones
	var arm_off_l: int = int(_bones.get("arm_twist_offset_l", -1))
	var arm_str_l: int = int(_bones.get("arm_stretch_l", -1))
	var arm_tw_l: int = int(_bones.get("arm_twist_l", -1))
	if arm_off_l >= 0 and arm_str_l >= 0:
		_arm_prox_l = arm_off_l
		_arm_dist_l = arm_str_l
	else:
		_arm_prox_l = arm_str_l
		_arm_dist_l = arm_tw_l

	var arm_off_r: int = int(_bones.get("arm_twist_offset_r", -1))
	var arm_str_r: int = int(_bones.get("arm_stretch_r", -1))
	var arm_tw_r: int = int(_bones.get("arm_twist_r", -1))
	if arm_off_r >= 0 and arm_str_r >= 0:
		_arm_prox_r = arm_off_r
		_arm_dist_r = arm_str_r
	else:
		_arm_prox_r = arm_str_r
		_arm_dist_r = arm_tw_r

	# Proximal vs distal thigh bones
	var th_str_l: int = int(_bones.get("thigh_stretch_l", -1))
	var th_tw_l: int = int(_bones.get("thigh_twist_l", -1))
	if th_tw_l >= 0 and th_str_l >= 0 and (_crest[th_tw_l] as Transform3D).origin.y > (_crest[th_str_l] as Transform3D).origin.y + 0.05:
		_thigh_prox_l = th_tw_l
		_thigh_dist_l = th_str_l
	else:
		_thigh_prox_l = th_str_l
		_thigh_dist_l = th_tw_l

	var th_str_r: int = int(_bones.get("thigh_stretch_r", -1))
	var th_tw_r: int = int(_bones.get("thigh_twist_r", -1))
	if th_tw_r >= 0 and th_str_r >= 0 and (_crest[th_tw_r] as Transform3D).origin.y > (_crest[th_str_r] as Transform3D).origin.y + 0.05:
		_thigh_prox_r = th_tw_r
		_thigh_dist_r = th_str_r
	else:
		_thigh_prox_r = th_str_r
		_thigh_dist_r = th_tw_r

	# Pull exact calibration from V5ARPCharacterAnimator if present, else compute directly
	var pulled_calib: bool = false
	if _arp_animator != null and is_instance_valid(_arp_animator) and _arp_animator.has_method("get_calibration_info"):
		var info: Dictionary = _arp_animator.call("get_calibration_info") as Dictionary
		if bool(info.get("bound", false)):
			_q_down_l = (info.get("q_down_l", Quaternion.IDENTITY) as Quaternion).normalized()
			_q_down_r = (info.get("q_down_r", Quaternion.IDENTITY) as Quaternion).normalized()
			_clavicle_drop_l = float(info.get("clavicle_drop_l", -0.26))
			_clavicle_drop_r = -_clavicle_drop_l
			_char_height_scale = float(info.get("char_height_scale", _char_height_scale))
			_rest_foot_y = float(info.get("rest_foot_y", _rest_foot_y))
			pulled_calib = true

	if not pulled_calib:
		_q_down_l = _compute_arm_down_quaternion(_arm_prox_l, int(_bones.get("forearm_l", -1)), 1.0)
		_q_down_r = _compute_arm_down_quaternion(_arm_prox_r, int(_bones.get("forearm_r", -1)), -1.0)
		var sh_l: int = int(_bones.get("shoulder_l", -1))
		if sh_l >= 0 and _arm_prox_l >= 0 and _crest.has(sh_l) and _crest.has(_arm_prox_l):
			var clav_span: float = ((_crest[_arm_prox_l] as Transform3D).origin - (_crest[sh_l] as Transform3D).origin).length()
			var drop_rad: float = clampf(0.18 + clav_span * 1.15, 0.20, 0.36)
			_clavicle_drop_l = -drop_rad
			_clavicle_drop_r = drop_rad
		else:
			_clavicle_drop_l = -0.26
			_clavicle_drop_r = 0.26

	_is_bound = true


func _apply_emote_overlay(pose: Dictionary, emote_weight: float, cross_alpha: float) -> void:
	var c_pose: Dictionary = {}
	var q_accum: Dictionary = {}
	var driven_order: Array[int] = []

	var hips_idx: int = int(_bones.get("hips", -1))
	if hips_idx < 0 or not _crest.has(hips_idx):
		return

	# 1. Pelvis / Root
	var q_hips: Quaternion = Quaternion.from_euler(pose["hips_rot"] as Vector3).normalized()
	var hips_rest: Transform3D = _crest[hips_idx] as Transform3D
	var hips_pos: Vector3 = hips_rest.origin + (pose["hips_offset"] as Vector3)
	c_pose[hips_idx] = Transform3D(Basis(q_hips) * hips_rest.basis, hips_pos)
	q_accum[hips_idx] = q_hips
	driven_order.append(hips_idx)

	# 2. Spine -> Neck -> Head
	var spine_chain: Array = [
		["spine", hips_idx, pose["spine_rot"]],
		["spine1", int(_bones.get("spine", hips_idx)), pose["spine1_rot"]],
		["spine2", int(_bones.get("spine1", int(_bones.get("spine", hips_idx)))), pose["spine2_rot"]],
		["neck", int(_bones.get("spine2", hips_idx)), pose["neck_rot"]],
		["head", int(_bones.get("neck", int(_bones.get("spine2", hips_idx)))), pose["head_rot"]],
	]
	for item: Array in spine_chain:
		var b_idx: int = int(_bones.get(String(item[0]), -1))
		var p_idx: int = int(item[1])
		if b_idx < 0 or p_idx < 0 or not c_pose.has(p_idx):
			continue
		var q_local: Quaternion = Quaternion.from_euler(item[2] as Vector3).normalized()
		var q_cur: Quaternion = ((q_accum[p_idx] as Quaternion) * q_local).normalized()
		_solve_fk_child(b_idx, p_idx, q_cur, c_pose, q_accum, driven_order)

	# 3. Arms
	var chest_idx: int = int(_bones.get("spine2", hips_idx))
	_solve_arm_chain("l", chest_idx, _arm_prox_l, _arm_dist_l, _q_down_l, pose, c_pose, q_accum, driven_order)
	_solve_arm_chain("r", chest_idx, _arm_prox_r, _arm_dist_r, _q_down_r, pose, c_pose, q_accum, driven_order)

	# 4. Legs
	_solve_leg_chain("l", hips_idx, _thigh_prox_l, _thigh_dist_l, pose, c_pose, q_accum, driven_order)
	_solve_leg_chain("r", hips_idx, _thigh_prox_r, _thigh_dist_r, pose, c_pose, q_accum, driven_order)

	# 5. Ground-clamp lowest foot so stances stay planted on Harare CBD sidewalks
	var fl: int = int(_bones.get("foot_l", -1))
	var fr: int = int(_bones.get("foot_r", -1))
	if fl >= 0 and fr >= 0 and c_pose.has(fl) and c_pose.has(fr):
		var lowest_y: float = minf((c_pose[fl] as Transform3D).origin.y, (c_pose[fr] as Transform3D).origin.y)
		var y_corr: float = clampf(_rest_foot_y - lowest_y, -0.05, 0.14)
		if absf(y_corr) > 0.0005:
			for b_idx: int in driven_order:
				var xf: Transform3D = c_pose[b_idx] as Transform3D
				xf.origin.y += y_corr
				c_pose[b_idx] = xf

	# 6. Snapshot clean base poses once per physics tick (prevents double-blending at >60 FPS)
	var cur_phys: int = Engine.get_physics_frames()
	if cur_phys != _last_captured_physics_frame:
		_last_captured_physics_frame = cur_phys
		for b_idx: int in driven_order:
			_base_local_pos[b_idx] = _skeleton.get_bone_pose_position(b_idx)
			_base_local_rot[b_idx] = _skeleton.get_bone_pose_rotation(b_idx).normalized()
		for f_idx: int in _finger_bones_l:
			_base_finger_rot[f_idx] = _skeleton.get_bone_pose_rotation(f_idx).normalized()
		for f_idx: int in _finger_bones_r:
			_base_finger_rot[f_idx] = _skeleton.get_bone_pose_rotation(f_idx).normalized()

	# 7. Smooth cross-fade between emotes in character-root space & convert to skeleton space
	var emote_s_pose: Dictionary = {}
	for b_idx: int in driven_order:
		var target_xf: Transform3D = c_pose[b_idx] as Transform3D
		var target_pos: Vector3 = target_xf.origin
		var target_scale: Vector3 = target_xf.basis.get_scale()
		var target_q: Quaternion = target_xf.basis.orthonormalized().get_rotation_quaternion().normalized()
		if not _emote_smooth_pos.has(b_idx):
			_emote_smooth_pos[b_idx] = target_pos
			_emote_smooth_rot[b_idx] = target_q
		else:
			_emote_smooth_pos[b_idx] = (_emote_smooth_pos[b_idx] as Vector3).lerp(target_pos, cross_alpha)
			_emote_smooth_rot[b_idx] = (_emote_smooth_rot[b_idx] as Quaternion).slerp(target_q, cross_alpha).normalized()
		var sm_char_xf := Transform3D(Basis(_emote_smooth_rot[b_idx] as Quaternion).scaled(target_scale), _emote_smooth_pos[b_idx] as Vector3)
		emote_s_pose[b_idx] = _char_to_skel * sm_char_xf

	# 8. Convert to parent-local poses in topological order and blend with base animator pose
	var written: Dictionary = {}
	var remaining: Array[int] = driven_order.duplicate()
	var max_passes: int = remaining.size() + 2
	var pass_i: int = 0
	while not remaining.is_empty() and pass_i < max_passes:
		pass_i += 1
		var next_rem: Array[int] = []
		for b_idx: int in remaining:
			var gp_idx: int = _skeleton.get_bone_parent(b_idx)
			if gp_idx >= 0 and emote_s_pose.has(gp_idx) and not written.has(gp_idx):
				next_rem.append(b_idx)
				continue
			var target_global: Transform3D = emote_s_pose[b_idx] as Transform3D
			var emote_local: Transform3D
			if gp_idx < 0:
				emote_local = target_global
			else:
				var parent_global: Transform3D = (emote_s_pose[gp_idx] as Transform3D) if emote_s_pose.has(gp_idx) else _skeleton.get_bone_global_pose(gp_idx)
				emote_local = parent_global.affine_inverse() * target_global

			var emote_pos: Vector3 = emote_local.origin
			var emote_rot: Quaternion = emote_local.basis.orthonormalized().get_rotation_quaternion().normalized()
			var base_pos: Vector3 = _base_local_pos.get(b_idx, emote_pos) as Vector3
			var base_rot: Quaternion = _base_local_rot.get(b_idx, emote_rot) as Quaternion

			_skeleton.set_bone_pose_position(b_idx, base_pos.lerp(emote_pos, emote_weight))
			_skeleton.set_bone_pose_rotation(b_idx, base_rot.slerp(emote_rot, emote_weight).normalized())
			written[b_idx] = true
		remaining = next_rem

	# 9. Blend finger curls (open palm for Harare Greet, fists for Ready Stance, grip for Phone)
	var target_curl_l: float = float(pose.get("finger_curl_l", 0.24))
	var target_curl_r: float = float(pose.get("finger_curl_r", 0.24))
	_emote_smooth_curl_l = lerpf(_emote_smooth_curl_l, target_curl_l, cross_alpha)
	_emote_smooth_curl_r = lerpf(_emote_smooth_curl_r, target_curl_r, cross_alpha)
	_apply_blended_finger_curl(_finger_bones_l, _emote_smooth_curl_l, emote_weight)
	_apply_blended_finger_curl(_finger_bones_r, _emote_smooth_curl_r, emote_weight)


func _solve_arm_chain(
	side: String,
	chest_idx: int,
	arm_prox_idx: int,
	arm_dist_idx: int,
	q_down: Quaternion,
	pose: Dictionary,
	c_pose: Dictionary,
	q_accum: Dictionary,
	driven_order: Array[int]
) -> void:
	if not c_pose.has(chest_idx):
		return
	var q_chest: Quaternion = q_accum[chest_idx] as Quaternion

	var sh_idx: int = int(_bones.get("shoulder_" + side, -1))
	var arm_parent_idx: int = chest_idx
	if sh_idx >= 0:
		var q_sh_local: Quaternion = Quaternion.from_euler(pose["shoulder_" + side + "_rot"] as Vector3).normalized()
		var q_sh: Quaternion = (q_chest * q_sh_local).normalized()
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
	var q_elbow_local: Quaternion = (Quaternion(Vector3.RIGHT, -elbow_bend) * Quaternion(Vector3.UP, fore_twist)).normalized()
	var q_fore_body: Quaternion = (q_upper_body * q_elbow_local).normalized()
	var q_fore_full: Quaternion = (q_fore_body * q_down).normalized()

	var fore_idx: int = int(_bones.get("forearm_" + side, -1))
	var hand_parent_idx: int = fore_parent_idx
	if fore_idx >= 0:
		_solve_fk_child(fore_idx, fore_parent_idx, q_fore_full, c_pose, q_accum, driven_order)
		hand_parent_idx = fore_idx

	var fore_tw_idx: int = int(_bones.get("forearm_twist_" + side, -1))
	if fore_tw_idx >= 0 and fore_tw_idx != fore_idx and hand_parent_idx >= 0:
		_solve_fk_child(fore_tw_idx, hand_parent_idx, q_fore_full, c_pose, q_accum, driven_order)

	var hand_idx: int = int(_bones.get("hand_" + side, -1))
	if hand_idx >= 0 and hand_parent_idx >= 0:
		var q_hand_local: Quaternion = Quaternion.from_euler(pose["hand_" + side + "_rot"] as Vector3).normalized()
		var q_hand_full: Quaternion = (q_fore_body * q_hand_local * q_down).normalized()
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
	var q_hips: Quaternion = q_accum[hips_idx] as Quaternion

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
	var leg_idx: int = int(_bones.get("leg_" + side, -1))
	var foot_parent_idx: int = leg_parent_idx
	if leg_idx >= 0:
		_solve_fk_child(leg_idx, leg_parent_idx, q_leg, c_pose, q_accum, driven_order)
		foot_parent_idx = leg_idx

	var leg_tw_idx: int = int(_bones.get("leg_twist_" + side, -1))
	if leg_tw_idx >= 0 and leg_tw_idx != leg_idx and foot_parent_idx >= 0:
		_solve_fk_child(leg_tw_idx, foot_parent_idx, q_leg, c_pose, q_accum, driven_order)

	var foot_idx: int = int(_bones.get("foot_" + side, -1))
	var toe_parent_idx: int = foot_parent_idx
	var q_foot: Quaternion = q_leg
	if foot_idx >= 0 and foot_parent_idx >= 0:
		var q_foot_local: Quaternion = Quaternion.from_euler(pose["foot_" + side + "_rot"] as Vector3).normalized()
		q_foot = (q_leg * q_foot_local).normalized()
		_solve_fk_child(foot_idx, foot_parent_idx, q_foot, c_pose, q_accum, driven_order)
		toe_parent_idx = foot_idx

	var toe_idx: int = int(_bones.get("toe_" + side, -1))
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
	if not _crest.has(parent_idx) or not _crest.has(bone_idx) or not c_pose.has(parent_idx):
		return
	var p_rest: Transform3D = _crest[parent_idx] as Transform3D
	var b_rest: Transform3D = _crest[bone_idx] as Transform3D
	var p_pose: Transform3D = c_pose[parent_idx] as Transform3D
	var q_parent: Quaternion = q_accum[parent_idx] as Quaternion
	var rest_offset: Vector3 = b_rest.origin - p_rest.origin
	var new_origin: Vector3 = p_pose.origin + (q_parent * rest_offset)
	c_pose[bone_idx] = Transform3D(Basis(q_cur) * b_rest.basis, new_origin)
	q_accum[bone_idx] = q_cur
	driven_order.append(bone_idx)


func _apply_blended_finger_curl(finger_indices: Array[int], curl_amount: float, weight: float) -> void:
	var curl_rad: float = clampf(curl_amount, 0.0, 1.0) * 0.72
	for f_idx: int in finger_indices:
		var bname: String = _skeleton.get_bone_name(f_idx).to_lower()
		if bname.contains("base"):
			continue
		var seg_scale: float = 0.75 if bname.contains("thumb") else 1.0
		var rest_q: Quaternion = _finger_rest_q.get(f_idx, Quaternion.IDENTITY) as Quaternion
		var emote_q: Quaternion = (rest_q * Quaternion(Vector3.RIGHT, curl_rad * seg_scale)).normalized()
		var base_q: Quaternion = _base_finger_rot.get(f_idx, rest_q) as Quaternion
		_skeleton.set_bone_pose_rotation(f_idx, base_q.slerp(emote_q, weight).normalized())


# =============================================================================
# Handheld Smartphone Prop for [3] Check Phone
# =============================================================================

func _ensure_phone_prop() -> void:
	if _phone_prop != null and is_instance_valid(_phone_prop):
		return
	if _skeleton == null or not is_instance_valid(_skeleton):
		return

	_phone_prop = Node3D.new()
	_phone_prop.name = "V5EmotePhoneProp"
	_phone_prop.visible = false

	# Matte obsidian smartphone body
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.072, 0.148, 0.008)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.07, 0.08, 0.10, 1.0)
	body_mat.metallic = 0.75
	body_mat.roughness = 0.28
	var body_mi := MeshInstance3D.new()
	body_mi.name = "PhoneBody"
	body_mi.mesh = body_mesh
	body_mi.material_override = body_mat
	_phone_prop.add_child(body_mi)

	# Subtle glowing OLED screen face
	var scr_mesh := QuadMesh.new()
	scr_mesh.size = Vector2(0.064, 0.136)
	var scr_mat := StandardMaterial3D.new()
	scr_mat.albedo_color = Color(0.18, 0.28, 0.38, 1.0)
	scr_mat.emission_enabled = true
	scr_mat.emission = Color(0.32, 0.54, 0.74, 1.0)
	scr_mat.emission_energy_multiplier = 0.65
	scr_mat.roughness = 0.12
	var scr_mi := MeshInstance3D.new()
	scr_mi.name = "PhoneScreen"
	scr_mi.mesh = scr_mesh
	scr_mi.material_override = scr_mat
	scr_mi.position = Vector3(0.0, 0.0, 0.0045)
	_phone_prop.add_child(scr_mi)

	_skeleton.add_child(_phone_prop)


func _update_phone_prop(smooth_w: float) -> void:
	if _display_emote_id != EMOTE_CHECK_PHONE or smooth_w < 0.25:
		_set_phone_prop_visible(false)
		return
	var hand_r_idx: int = int(_bones.get("hand_r", -1))
	if hand_r_idx < 0 or _skeleton == null or not is_instance_valid(_skeleton):
		_set_phone_prop_visible(false)
		return

	_ensure_phone_prop()
	if _phone_prop == null or not is_instance_valid(_phone_prop):
		return

	var hand_xf: Transform3D = _skeleton.get_bone_global_pose(hand_r_idx)
	var palm_offset := Transform3D(
		Basis.from_euler(Vector3(0.25, 0.0, 0.0)),
		Vector3(0.0, 0.075, 0.024)
	)
	_phone_prop.transform = hand_xf * palm_offset
	_phone_prop.visible = true


func _set_phone_prop_visible(vis: bool) -> void:
	if _phone_prop != null and is_instance_valid(_phone_prop):
		_phone_prop.visible = vis


func _cleanup_phone_prop() -> void:
	if _phone_prop != null and is_instance_valid(_phone_prop):
		_phone_prop.queue_free()
	_phone_prop = null


# =============================================================================
# Sleek 2-Second Harare Gold Emote Toast UI
# =============================================================================

func _ensure_toast_ui() -> void:
	if _toast_layer != null and is_instance_valid(_toast_layer):
		return

	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "V5PlayerEmotesToastLayer"
	_toast_layer.layer = TOAST_LAYER_ORDER
	add_child(_toast_layer)

	_toast_panel = PanelContainer.new()
	_toast_panel.name = "EmoteToastPanel"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_top = 1.0
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_bottom = 1.0
	_toast_panel.offset_left = -140.0
	_toast_panel.offset_right = 140.0
	_toast_panel.offset_top = -104.0
	_toast_panel.offset_bottom = -64.0
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast_panel.visible = false
	_toast_panel.add_theme_stylebox_override("panel", _make_toast_stylebox())
	_toast_layer.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.name = "EmoteToastLabel"
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.text = ""
	_toast_label.add_theme_font_size_override("font_size", 14)
	_toast_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94, 1.0))
	_toast_panel.add_child(_toast_label)


func _make_toast_stylebox() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.09, 0.84)
	sb.border_color = Color(0.92, 0.78, 0.46, 0.88)
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0.0, 3.0)
	return sb


func _show_toast(message: String) -> void:
	_ensure_toast_ui()
	if _toast_panel == null or _toast_label == null:
		return

	_toast_label.text = message
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
		_toast_tween = null

	_toast_panel.visible = true
	if not is_inside_tree():
		_toast_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
		return

	var hold_duration: float = maxf(0.1, TOAST_TOTAL_DURATION - TOAST_FADE_IN - TOAST_FADE_OUT)
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, TOAST_FADE_IN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_interval(hold_duration)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, TOAST_FADE_OUT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_toast_tween.tween_callback(func() -> void:
		if _toast_panel != null and is_instance_valid(_toast_panel):
			_toast_panel.visible = false
	)


# =============================================================================
# Signal Wiring & Rig Utility Helpers
# =============================================================================

func _connect_player_signals() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if _player.has_signal("character_changed") and not _player.is_connected("character_changed", _on_character_changed):
		_player.connect("character_changed", _on_character_changed)
	if _player.has_signal("vehicle_entered") and not _player.is_connected("vehicle_entered", _on_vehicle_entered):
		_player.connect("vehicle_entered", _on_vehicle_entered)
	if _player.has_signal("punched") and not _player.is_connected("punched", _on_player_punched):
		_player.connect("punched", _on_player_punched)


func _disconnect_player_signals() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if _player.has_signal("character_changed") and _player.is_connected("character_changed", _on_character_changed):
		_player.disconnect("character_changed", _on_character_changed)
	if _player.has_signal("vehicle_entered") and _player.is_connected("vehicle_entered", _on_vehicle_entered):
		_player.disconnect("vehicle_entered", _on_vehicle_entered)
	if _player.has_signal("punched") and _player.is_connected("punched", _on_player_punched):
		_player.disconnect("punched", _on_player_punched)


func _on_character_changed(_character_id: String, _display_name: String) -> void:
	rebind_skeleton()


func _on_vehicle_entered(_vehicle: Node3D) -> void:
	cancel_emote("vehicle")


func _on_player_punched(_punch_clip: String) -> void:
	cancel_emote("punch")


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


func _find_bone(skeleton: Skeleton3D, candidates: Array) -> int:
	for cand: Variant in candidates:
		var exact: int = skeleton.find_bone(String(cand))
		if exact >= 0:
			return exact
	var bcount: int = skeleton.get_bone_count()
	for cand: Variant in candidates:
		var prefix: String = String(cand) + "_"
		for idx: int in range(bcount):
			var bn: String = skeleton.get_bone_name(idx)
			if bn.begins_with(prefix) and not bn.contains("_end_"):
				var tail: String = bn.substr(prefix.length())
				if tail.is_valid_int():
					return idx
	return -1


func _compute_arm_down_quaternion(shoulder_bone_idx: int, elbow_bone_idx: int, side_sign: float) -> Quaternion:
	var target_down_dir: Vector3 = Vector3(side_sign * 0.12, -0.992, 0.015).normalized()
	var rest_arm_dir: Vector3 = Vector3(side_sign, 0.0, 0.0)
	if shoulder_bone_idx >= 0 and elbow_bone_idx >= 0 and _crest.has(shoulder_bone_idx) and _crest.has(elbow_bone_idx):
		var v: Vector3 = (_crest[elbow_bone_idx] as Transform3D).origin - (_crest[shoulder_bone_idx] as Transform3D).origin
		if v.length_squared() > 1e-6:
			rest_arm_dir = v.normalized()
	return Quaternion(rest_arm_dir, target_down_dir).normalized()


func _is_finger_bone_name(low_name: String) -> bool:
	return (
		low_name.contains("index")
		or low_name.contains("middle")
		or low_name.contains("ring")
		or low_name.contains("pinky")
		or low_name.contains("thumb")
	)


func _is_left_bone(low_name: String) -> bool:
	return low_name.ends_with(".l") or low_name.contains(".l_")


func _is_right_bone(low_name: String) -> bool:
	return low_name.ends_with(".r") or low_name.contains(".r_")
