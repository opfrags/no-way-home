class_name V5Mission1Cutscene
extends Node3D
## =============================================================================
## No Way Home (V5) — Mission 01 In-Engine GTA-Style Cinematic Cutscene Director
## -----------------------------------------------------------------------------
## 18.0-second, 5-shot real-time in-engine cutscene grounded to Joina City Mall
## (WORLD_ORIGIN = Vector3(-519.20, 0.0, 289.00)), the Centenary Footbridge /
## NW Entrance corridor, the glowing Econet Tech Shop, and the Joina Atrium:
##
##   - Shot 1 (0.0s–3.5s)   Establishing Entrance Sweep (Footbridge/NW -> Econet)
##   - Shot 2 (3.5s–7.0s)   Protagonist Hero Walk-In (low-angle tracking + ARP walk)
##   - Shot 3 (7.0s–11.5s)  Aria Blake Reveal (Over-the-Shoulder + talk gesture)
##   - Shot 4 (11.5s–15.5s) Protagonist Reverse Close-Up (2-beat dialogue exchange)
##   - Shot 5 (15.5s–18.0s) Mission Title Card ("MISSION 01 — FIRST CONTACT AT JOINA")
##                          & seamless gameplay handoff into V5HarareMissions
##
## Controls:
##   - [V]            Trigger cutscene anytime during gameplay
##   - [Space]/[Esc]  Cleanly skip cutscene & hand back gameplay control
##
## Public API:
##   - setup(p_player, p_crowd_manager, p_missions_manager, p_econet_shop) -> void
##   - play_cutscene() -> void
##   - stop_cutscene() -> void
## =============================================================================

signal cutscene_started()
signal cutscene_shot_changed(shot_index: int, shot_name: String)
signal cutscene_finished(was_skipped: bool)

# -----------------------------------------------------------------------------
# Timeline Constants (Seconds)
# -----------------------------------------------------------------------------
const SHOT_1_START: float = 0.0
const SHOT_1_END: float = 3.5
const SHOT_2_START: float = 3.5
const SHOT_2_END: float = 7.0
const SHOT_3_START: float = 7.0
const SHOT_3_END: float = 11.5
const SHOT_4_START: float = 11.5
const SHOT_4_END: float = 15.5
const SHOT_5_START: float = 15.5
const SHOT_5_END: float = 18.0
const TOTAL_DURATION: float = 18.0

const LETTERBOX_ASPECT: float = 2.35
const LETTERBOX_MIN_FRAC: float = 0.105
const LETTERBOX_MAX_FRAC: float = 0.155
const LETTERBOX_SLIDE_DURATION: float = 0.55
const CUTSCENE_CANVAS_LAYER: int = 120

const MISSION_1_ID: String = "first_contact_joina"
const ARIA_HERO_ID: String = "hero_aria_blake"

# -----------------------------------------------------------------------------
# Canonical Joina City V2 World Anchors (from JoinaCityV2Loader & V5NPCCrowdManager)
# -----------------------------------------------------------------------------
const JOINA_WORLD_ORIGIN: Vector3 = Vector3(-519.20, 0.0, 289.00)
const NW_ENTRANCE_PORTAL_POS: Vector3 = Vector3(-553.20, 2.25, 281.00)
const DEFAULT_ARIA_POS: Vector3 = Vector3(-515.80, 0.0, 263.50)
const DEFAULT_ECONET_POS: Vector3 = Vector3(-547.00, 1.35, 273.90)
const DEFAULT_ECONET_ENTRANCE_POS: Vector3 = Vector3(-547.00, 0.0, 280.30)
const DEFAULT_HERO_WALK_START: Vector3 = Vector3(-546.20, 0.0, 280.60)
const DEFAULT_HERO_WALK_END: Vector3 = Vector3(-517.90, 0.0, 264.60)
## Elevated Front Precinct establishing start: frames Centenary Footbridge, Jason Moyo Ave &
## Julius Nyerere Way Harare traffic, ordered sidewalk pedestrians, and NW Entrance portal.
## V11 Elevated Front Precinct establishing start: frames Centenary Footbridge,
## towering Julius Nyerere Way Royal Palms, surrounding Harare CBD buildings,
## Jason Moyo Ave AAA traffic, and sweeps into the glowing Econet & Joina Atrium.
const DEFAULT_FOOTBRIDGE_SWEEP_START: Vector3 = Vector3(-572.00, 7.60, 256.00)
const DEFAULT_FOOTBRIDGE_SWEEP_END: Vector3 = Vector3(-546.80, 2.05, 282.40)

# V11 Harare Highveld Cutscene Atmosphere Constants
const HIGHVELD_EXPOSURE: float = 0.88
const HIGHVELD_FOG_COLOR := Color(0.86, 0.75, 0.62, 1.0)
const HIGHVELD_FOG_DENSITY: float = 0.0018
const HIGHVELD_FOG_SKY_AFFECT: float = 0.30

# -----------------------------------------------------------------------------
# Harare Cinema Palette
# -----------------------------------------------------------------------------
const COLOR_BLACK := Color(0.0, 0.0, 0.0, 1.0)
const COLOR_GOLD := Color(0.95, 0.77, 0.30, 1.0)
const COLOR_GOLD_SOFT := Color(0.95, 0.77, 0.30, 0.72)
const COLOR_TEAL_SPEAKER := Color(0.36, 0.86, 0.82, 1.0)
const COLOR_SUBTITLE_TEXT := Color(0.97, 0.97, 0.96, 1.0)
const COLOR_SUBTITLE_BG := Color(0.02, 0.03, 0.06, 0.78)
const COLOR_HINT_TEXT := Color(0.78, 0.78, 0.76, 0.72)

const SHOT_NAMES: PackedStringArray = [
	"Establishing Entrance Sweep",
	"Protagonist Hero Walk-In",
	"Aria Blake Reveal (OTS)",
	"Protagonist Reverse Close-Up",
	"Mission Title Card & Handoff",
]

# -----------------------------------------------------------------------------
# External Scene References
# -----------------------------------------------------------------------------
var _player: Node3D = null
var _crowd_manager: Node = null
var _missions_manager: Node = null
var _econet_shop: Node = null

# -----------------------------------------------------------------------------
# Runtime Cutscene State
# -----------------------------------------------------------------------------
var _is_playing: bool = false
var _elapsed: float = 0.0
var _current_shot: int = -1
var _was_skipped: bool = false

var _cutscene_camera: Camera3D = null
var _previous_camera: Camera3D = null
var _previous_input_locked: bool = false
var _previous_player_physics: bool = true
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _hidden_hud_layers: Array[CanvasLayer] = []

# Dynamic stage anchors computed at play_cutscene() start
var _econet_anchor: Vector3 = DEFAULT_ECONET_POS
var _aria_anchor: Vector3 = DEFAULT_ARIA_POS
var _hero_start_pos: Vector3 = DEFAULT_HERO_WALK_START
var _hero_stop_pos: Vector3 = DEFAULT_HERO_WALK_END
var _sweep_start_pos: Vector3 = DEFAULT_FOOTBRIDGE_SWEEP_START
var _sweep_end_pos: Vector3 = DEFAULT_FOOTBRIDGE_SWEEP_END

var _aria_node: Node3D = null
var _aria_initial_yaw: float = 0.0
var _aria_arp_animator: Node = null
var _player_anim_driver: Node = null
var _player_arp_animator: Node = null
var _last_hero_pos: Vector3 = DEFAULT_HERO_WALK_START
var _cove_lights_root: Node3D = null
var _cached_world_env: Environment = null
var _saved_env_state: Dictionary = {}

# -----------------------------------------------------------------------------
# Cinema Overlay UI Nodes (CanvasLayer)
# -----------------------------------------------------------------------------
var _ui_layer: CanvasLayer = null
var _ui_root: Control = null
var _top_bar: ColorRect = null
var _bottom_bar: ColorRect = null
var _fade_rect: ColorRect = null

var _subtitle_panel: PanelContainer = null
var _subtitle_speaker_label: Label = null
var _subtitle_body_label: Label = null
var _skip_hint_label: Label = null

var _title_card_root: Control = null
var _title_card_bg: ColorRect = null
var _title_kicker_label: Label = null
var _title_main_label: Label = null
var _title_accent_line: ColorRect = null
var _title_location_label: Label = null

var _active_subtitle_key: String = ""


# =============================================================================
# LIFECYCLE
# =============================================================================

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_ensure_ui()


func _exit_tree() -> void:
	if _is_playing:
		stop_cutscene()


# =============================================================================
# PUBLIC API
# =============================================================================

func setup(
	p_player: Node3D,
	p_crowd_manager: Node = null,
	p_missions_manager: Node = null,
	p_econet_shop: Node = null
) -> void:
	_player = p_player
	_crowd_manager = p_crowd_manager
	_missions_manager = p_missions_manager
	_econet_shop = p_econet_shop
	_ensure_ui()


func play_cutscene() -> void:
	if _is_playing:
		return

	_ensure_ui()
	_resolve_scene_references()
	_compute_stage_anchors()

	_is_playing = true
	_elapsed = 0.0
	_current_shot = -1
	_was_skipped = false
	_active_subtitle_key = ""

	# 1. Lock player controls & take over choreography cleanly
	_previous_input_locked = false
	_previous_player_physics = true
	if _player != null and is_instance_valid(_player):
		if _player.has_method("is_input_locked"):
			_previous_input_locked = bool(_player.call("is_input_locked"))
		if _player.has_method("set_input_locked"):
			_player.call("set_input_locked", true)
		_previous_player_physics = _player.is_physics_processing()
		_player.set_physics_process(false)
		if _player is CharacterBody3D:
			(_player as CharacterBody3D).velocity = Vector3.ZERO
		_player.global_position = _hero_start_pos
		_face_node_toward(_player, _hero_stop_pos, 1.0)

	# 2. Save mouse mode & hide regular HUD clutter
	_previous_mouse_mode = Input.mouse_mode
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	_hide_external_hud_layers()

	# 3. Prepare Aria Blake (facing away toward the atrium kiosk before her Shot 3 turn)
	if _aria_node != null and is_instance_valid(_aria_node):
		_aria_node.visible = true
		_aria_initial_yaw = _aria_node.rotation.y
		var to_hero: Vector3 = _hero_stop_pos - _aria_node.global_position
		to_hero.y = 0.0
		if to_hero.length_squared() > 0.01:
			var hero_yaw: float = atan2(to_hero.x, to_hero.z)
			_aria_node.rotation.y = hero_yaw + deg_to_rad(135.0)
	if _crowd_manager != null and is_instance_valid(_crowd_manager) and _crowd_manager.has_method("clear_talking_npc"):
		_crowd_manager.call("clear_talking_npc")

	# 4. Apply V11 Harare Highveld atmosphere & warm interior mall cove fill lights
	_last_hero_pos = _hero_start_pos
	_apply_highveld_cutscene_atmosphere()

	# 5. Spawn & activate cinema Camera3D
	_spawn_cutscene_camera()

	# 5. Show cinema UI overlay with bars retracted at t=0
	if _ui_layer != null and is_instance_valid(_ui_layer):
		_ui_layer.visible = true
	_set_letterbox_progress(0.0)
	_set_fade_alpha(1.0)
	_set_subtitle("", "")
	_set_title_card_alpha(0.0)
	if _skip_hint_label != null:
		_skip_hint_label.visible = true

	# Prime Shot 1 immediately at t=0
	_enter_shot(0)
	_apply_shot_1(0.0, 0.016)

	set_process(true)
	cutscene_started.emit()


func stop_cutscene() -> void:
	if not _is_playing:
		return

	_is_playing = false
	set_process(false)

	# 1. Clear Aria talking state & restore Aria orientation gracefully
	if _crowd_manager != null and is_instance_valid(_crowd_manager) and _crowd_manager.has_method("clear_talking_npc"):
		_crowd_manager.call("clear_talking_npc")
	if _aria_node != null and is_instance_valid(_aria_node):
		var to_hero: Vector3 = _hero_stop_pos - _aria_node.global_position
		to_hero.y = 0.0
		if to_hero.length_squared() > 0.01:
			_aria_node.rotation.y = atan2(to_hero.x, to_hero.z)

	# 2. Place protagonist cleanly at the atrium handoff spot and align gameplay camera behind them
	if _player != null and is_instance_valid(_player):
		_player.global_position = _hero_stop_pos
		_face_node_toward(_player, _aria_anchor, 1.0)
		_drive_protagonist_animation(0.016, "idle", 0.0, true)
		_align_player_camera_for_handoff()
		_player.set_physics_process(_previous_player_physics)
		if _player.has_method("set_input_locked"):
			_player.call("set_input_locked", false)

	# 2b. Restore original WorldEnvironment & remove temporary V11 cutscene cove lights
	_restore_highveld_cutscene_atmosphere()

	# 3. Restore gameplay camera & dispose cutscene camera
	if _previous_camera != null and is_instance_valid(_previous_camera):
		_previous_camera.current = true
	_previous_camera = null

	if _cutscene_camera != null and is_instance_valid(_cutscene_camera):
		_cutscene_camera.current = false
		_cutscene_camera.queue_free()
	_cutscene_camera = null

	# 4. Hide cinema UI & restore regular HUD layers + mouse mode
	_set_letterbox_progress(0.0)
	_set_fade_alpha(0.0)
	_set_subtitle("", "")
	_set_title_card_alpha(0.0)
	if _ui_layer != null and is_instance_valid(_ui_layer):
		_ui_layer.visible = false
	_restore_external_hud_layers()

	if DisplayServer.get_name() != "headless":
		if _player != null and is_instance_valid(_player) and bool(_player.get("capture_mouse_on_ready")):
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		else:
			Input.set_mouse_mode(_previous_mouse_mode)

	# 5. Activate Mission 1 in V5HarareMissions
	_activate_mission_1()

	var skipped: bool = _was_skipped
	_current_shot = -1
	cutscene_finished.emit(skipped)


func is_playing() -> bool:
	return _is_playing


func get_elapsed_time() -> float:
	return _elapsed


func get_current_shot_index() -> int:
	return _current_shot


# =============================================================================
# INPUT HANDLING ([V] Trigger, [Space]/[Esc] Skip)
# =============================================================================

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if _is_text_input_focused():
		return

	if _is_playing:
		if kev.keycode == KEY_SPACE or kev.keycode == KEY_ESCAPE:
			_was_skipped = true
			stop_cutscene()
			_consume_input()
		return

	if kev.keycode == KEY_V and not kev.ctrl_pressed and not kev.alt_pressed and not kev.meta_pressed:
		play_cutscene()
		_consume_input()


# =============================================================================
# TIMELINE PLAYBACK
# =============================================================================

func _process(delta: float) -> void:
	if not _is_playing:
		return

	var dt: float = clampf(delta, 0.0, 0.05)
	_elapsed += dt

	if _elapsed >= TOTAL_DURATION:
		_was_skipped = false
		stop_cutscene()
		return

	# Letterbox bars slide in smoothly at start and retract smoothly at end
	var bar_progress: float = 1.0
	if _elapsed < LETTERBOX_SLIDE_DURATION:
		bar_progress = _ease_out_cubic(_elapsed / LETTERBOX_SLIDE_DURATION)
	elif _elapsed > TOTAL_DURATION - LETTERBOX_SLIDE_DURATION:
		var remain: float = (TOTAL_DURATION - _elapsed) / LETTERBOX_SLIDE_DURATION
		bar_progress = _ease_in_out_cubic(clampf(remain, 0.0, 1.0))
	_set_letterbox_progress(bar_progress)

	# Opening black fade-in (0.0s -> 0.45s)
	if _elapsed < 0.45:
		_set_fade_alpha(1.0 - _ease_out_cubic(_elapsed / 0.45))
	else:
		_set_fade_alpha(0.0)

	# Determine active shot & execute shot director logic
	if _elapsed < SHOT_1_END:
		if _current_shot != 0:
			_enter_shot(0)
		_apply_shot_1((_elapsed - SHOT_1_START) / (SHOT_1_END - SHOT_1_START), dt)
	elif _elapsed < SHOT_2_END:
		if _current_shot != 1:
			_enter_shot(1)
		_apply_shot_2((_elapsed - SHOT_2_START) / (SHOT_2_END - SHOT_2_START), dt)
	elif _elapsed < SHOT_3_END:
		if _current_shot != 2:
			_enter_shot(2)
		_apply_shot_3((_elapsed - SHOT_3_START) / (SHOT_3_END - SHOT_3_START), dt)
	elif _elapsed < SHOT_4_END:
		if _current_shot != 3:
			_enter_shot(3)
		_apply_shot_4((_elapsed - SHOT_4_START) / (SHOT_4_END - SHOT_4_START), dt)
	else:
		if _current_shot != 4:
			_enter_shot(4)
		_apply_shot_5((_elapsed - SHOT_5_START) / (SHOT_5_END - SHOT_5_START), dt)

	_update_subtitles_for_time(_elapsed)


func _enter_shot(shot_idx: int) -> void:
	_current_shot = shot_idx
	var shot_name: String = SHOT_NAMES[shot_idx] if shot_idx >= 0 and shot_idx < SHOT_NAMES.size() else "Shot %d" % (shot_idx + 1)

	match shot_idx:
		0:
			_set_title_card_alpha(0.0)
			if _player != null and is_instance_valid(_player):
				_player.global_position = _hero_start_pos
				_face_node_toward(_player, _hero_stop_pos, 1.0)
		1:
			# Snap protagonist to walk start so the low-angle hero walk-in starts cleanly
			_last_hero_pos = _hero_start_pos
			if _player != null and is_instance_valid(_player):
				_player.global_position = _hero_start_pos
				_face_node_toward(_player, _hero_stop_pos, 1.0)
		2:
			# Protagonist arrives facing Aria; Aria begins turning & talking
			if _player != null and is_instance_valid(_player):
				_player.global_position = _hero_stop_pos
				_face_node_toward(_player, _aria_anchor, 1.0)
			if _crowd_manager != null and is_instance_valid(_crowd_manager) and _aria_node != null and is_instance_valid(_aria_node):
				if _crowd_manager.has_method("set_talking_npc"):
					_crowd_manager.call("set_talking_npc", _aria_node, _hero_stop_pos)
		3:
			if _player != null and is_instance_valid(_player):
				_player.global_position = _hero_stop_pos
				_face_node_toward(_player, _aria_anchor, 1.0)
		4:
			if _crowd_manager != null and is_instance_valid(_crowd_manager) and _crowd_manager.has_method("clear_talking_npc"):
				_crowd_manager.call("clear_talking_npc")
			if _player != null and is_instance_valid(_player):
				_player.global_position = _hero_stop_pos
				_face_node_toward(_player, _aria_anchor, 1.0)

	cutscene_shot_changed.emit(shot_idx, shot_name)


# -----------------------------------------------------------------------------
# Shot 1 (0.0s–3.5s): Establishing Entrance Sweep
# Camera glides from Centenary Footbridge / NW Underground Parking approach
# into Joina City Mall framing the glowing blue-and-red Econet Tech Shop.
# -----------------------------------------------------------------------------
func _apply_shot_1(u: float, dt: float) -> void:
	var t: float = _ease_in_out_cubic(clampf(u, 0.0, 1.0))
	# V11 Quadratic Bezier from elevated Julius Nyerere Royal Palms & Centenary Footbridge
	# straight through the NW Entrance portal past the glowing Econet Tech Shop into Joina Atrium.
	var p0: Vector3 = _sweep_start_pos
	var p1: Vector3 = NW_ENTRANCE_PORTAL_POS + Vector3(-1.8, 0.45, -1.2)
	var p2: Vector3 = _sweep_end_pos
	var omt: float = 1.0 - t
	var cam_pos: Vector3 = p0 * (omt * omt) + p1 * (2.0 * omt * t) + p2 * (t * t)

	# Frame Joina City curved tower + Royal Palms + Centenary Footbridge, then lock onto Econet & Atrium
	var look_start: Vector3 = Vector3(-538.00, 6.20, 279.00)
	var look_mid: Vector3 = _econet_anchor + Vector3(0.6, 0.35, 3.6)
	var look_end: Vector3 = JOINA_WORLD_ORIGIN.lerp(_econet_anchor, 0.55) + Vector3(0.0, 2.10, 0.0)
	var look_target: Vector3 = look_start.lerp(look_mid, clampf(t * 1.35, 0.0, 1.0)).lerp(look_end, clampf((t - 0.42) / 0.58, 0.0, 1.0))

	_apply_camera_pose(cam_pos, look_target, lerpf(54.0, 46.0, t), 0.008)
	_drive_protagonist_animation(dt, "idle", 0.0, false)


# -----------------------------------------------------------------------------
# Shot 2 (3.5s–7.0s): Protagonist V5 Hero Walk-In
# Low-angle hero tracking shot showcasing Protagonist V5's fitted streetwear
# jersey with exact 1:1 stride-matched locomotion past Econet into Joina Atrium.
# -----------------------------------------------------------------------------
func _apply_shot_2(u: float, dt: float) -> void:
	var clamped_u: float = clampf(u, 0.0, 1.0)
	var walk_t: float = _ease_in_out_quad(clamped_u)
	var hero_pos: Vector3 = _hero_start_pos.lerp(_hero_stop_pos, walk_t)
	var walk_dir: Vector3 = (_hero_stop_pos - _hero_start_pos)
	walk_dir.y = 0.0
	var walk_dist: float = walk_dir.length()
	var fwd: Vector3 = walk_dir.normalized() if walk_dist > 0.01 else Vector3(0.7, 0.0, 0.7).normalized()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x).normalized()

	# Exact per-frame displacement speed so foot strides match ground translation 1:1 (zero gliding)
	var planar_disp: Vector3 = hero_pos - _last_hero_pos
	planar_disp.y = 0.0
	var actual_speed: float = planar_disp.length() / maxf(dt, 0.004)
	_last_hero_pos = hero_pos

	if _player != null and is_instance_valid(_player):
		_player.global_position = hero_pos
		_face_node_toward(_player, _hero_stop_pos, minf(1.0, dt * 10.0))

	if clamped_u < 0.92 and actual_speed > 0.08:
		_drive_protagonist_animation(dt, "walk", actual_speed, false)
	else:
		_drive_protagonist_animation(dt, "idle", 0.0, false)

	# Hero 3/4 tracking camera ahead-and-left, framing fitted jersey & glowing Econet behind
	var lead_offset: Vector3 = fwd * lerpf(3.35, 2.45, walk_t) - right * lerpf(1.70, 1.15, walk_t)
	var cam_pos: Vector3 = hero_pos + lead_offset + Vector3(0.0, lerpf(1.02, 1.28, walk_t), 0.0)
	var look_target: Vector3 = hero_pos + Vector3(0.0, 1.22, 0.0) + fwd * 0.25
	_apply_camera_pose(cam_pos, look_target, lerpf(42.0, 38.0, walk_t), 0.012)


# -----------------------------------------------------------------------------
# Shot 3 (7.0s–11.5s): Aria Blake Reveal (Over-the-Shoulder)
# Aria turns from the atrium kiosk toward the Protagonist with expressive talk
# gesture while delivering her warning line.
# -----------------------------------------------------------------------------
func _apply_shot_3(u: float, dt: float) -> void:
	var t: float = _ease_in_out_cubic(clampf(u, 0.0, 1.0))
	var hero_to_aria: Vector3 = _aria_anchor - _hero_stop_pos
	hero_to_aria.y = 0.0
	var fwd: Vector3 = hero_to_aria.normalized() if hero_to_aria.length_squared() > 0.01 else Vector3(1.0, 0.0, -0.4).normalized()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x).normalized()

	# Turn Aria smoothly toward the Protagonist & drive her talk gesture
	if _aria_node != null and is_instance_valid(_aria_node):
		var aria_to_hero: Vector3 = _hero_stop_pos - _aria_node.global_position
		aria_to_hero.y = 0.0
		if aria_to_hero.length_squared() > 0.01:
			var target_yaw: float = atan2(aria_to_hero.x, aria_to_hero.z)
			_aria_node.rotation.y = lerp_angle(_aria_node.rotation.y, target_yaw, minf(1.0, dt * 5.2))
		_drive_aria_fallback_animation(dt, "talk")

	_drive_protagonist_animation(dt, "idle", 0.0, false)

	# Over-the-shoulder framing behind Protagonist's right shoulder looking at Aria's face/upper torso
	var cam_start: Vector3 = _hero_stop_pos - fwd * 1.15 + right * 0.72 + Vector3(0.0, 1.54, 0.0)
	var cam_end: Vector3 = _hero_stop_pos - fwd * 0.88 + right * 0.58 + Vector3(0.0, 1.52, 0.0)
	var cam_pos: Vector3 = cam_start.lerp(cam_end, t)
	var look_target: Vector3 = _aria_anchor + Vector3(0.0, 1.48, 0.0)
	_apply_camera_pose(cam_pos, look_target, lerpf(38.0, 34.0, t), 0.008)


# -----------------------------------------------------------------------------
# Shot 4 (11.5s–15.5s): Protagonist Reverse Close-Up
# Two-beat dialogue exchange: Protagonist presses Aria about his brother's
# shipment; Aria points him to the TM Pick n Pay loading bay & warns of Viper.
# -----------------------------------------------------------------------------
func _apply_shot_4(u: float, dt: float) -> void:
	var t: float = _ease_in_out_cubic(clampf(u, 0.0, 1.0))
	var aria_to_hero: Vector3 = _hero_stop_pos - _aria_anchor
	aria_to_hero.y = 0.0
	var fwd: Vector3 = aria_to_hero.normalized() if aria_to_hero.length_squared() > 0.01 else Vector3(-1.0, 0.0, 0.4).normalized()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x).normalized()

	# Protagonist talks during first half (11.5s–13.45s), listens intensely during Aria's reply
	var protagonist_speaking: bool = _elapsed < 13.45
	_drive_protagonist_animation(dt, "talk" if protagonist_speaking else "idle", 0.0, false)
	if _aria_node != null and is_instance_valid(_aria_node):
		_drive_aria_fallback_animation(dt, "idle" if protagonist_speaking else "talk")

	# Tight reverse close-up from Aria's side looking into Protagonist's face & shoulders
	var cam_start: Vector3 = _aria_anchor - fwd * 0.42 + right * 0.56 + Vector3(0.0, 1.56, 0.0)
	var cam_end: Vector3 = _aria_anchor - fwd * 0.12 + right * 0.46 + Vector3(0.0, 1.54, 0.0)
	var cam_pos: Vector3 = cam_start.lerp(cam_end, t)
	var look_target: Vector3 = _hero_stop_pos + Vector3(0.0, 1.54, 0.0)
	_apply_camera_pose(cam_pos, look_target, lerpf(35.0, 32.0, t), 0.007)


# -----------------------------------------------------------------------------
# Shot 5 (15.5s–18.0s): Mission Title Card & Seamless Gameplay Handoff
# Camera glides smoothly behind the Protagonist into third-person gameplay
# framing while the gold-on-black "MISSION 01 — FIRST CONTACT AT JOINA" card
# fades in and out.
# -----------------------------------------------------------------------------
func _apply_shot_5(u: float, dt: float) -> void:
	var t: float = _ease_in_out_cubic(clampf(u, 0.0, 1.0))
	var hero_to_aria: Vector3 = _aria_anchor - _hero_stop_pos
	hero_to_aria.y = 0.0
	var fwd: Vector3 = hero_to_aria.normalized() if hero_to_aria.length_squared() > 0.01 else Vector3(1.0, 0.0, -0.4).normalized()

	_drive_protagonist_animation(dt, "idle", 0.0, false)

	# Glide from dramatic mid-wide behind Protagonist right into gameplay SpringArm3D distance
	var cam_start: Vector3 = _hero_stop_pos - fwd * 2.4 + Vector3(0.0, 1.85, 0.0)
	var cam_end: Vector3 = _hero_stop_pos - fwd * 4.2 + Vector3(0.0, 2.25, 0.0)
	var cam_pos: Vector3 = cam_start.lerp(cam_end, t)
	var look_target: Vector3 = _hero_stop_pos + Vector3(0.0, 1.48, 0.0) + fwd * 1.2
	_apply_camera_pose(cam_pos, look_target, lerpf(48.0, 68.0, t), 0.004)

	# Gold-on-black Mission Title Card envelope:
	# 15.50s–15.90s fade in, 15.90s–17.20s hold, 17.20s–17.85s fade out
	var card_alpha: float = 0.0
	if _elapsed < 15.90:
		card_alpha = _ease_out_cubic((_elapsed - 15.50) / 0.40)
	elif _elapsed < 17.20:
		card_alpha = 1.0
	elif _elapsed < 17.85:
		card_alpha = 1.0 - _ease_in_out_cubic((_elapsed - 17.20) / 0.65)
	_set_title_card_alpha(clampf(card_alpha, 0.0, 1.0))


# =============================================================================
# SUBTITLES
# =============================================================================

func _update_subtitles_for_time(t: float) -> void:
	if t >= 7.25 and t < 11.35:
		_set_subtitle(
			"ARIA BLAKE",
			"\"You made it. Stay off the main escalators — keep moving past the Econet shop.\"",
			COLOR_TEAL_SPEAKER
		)
	elif t >= 11.60 and t < 13.45:
		_set_subtitle(
			"PROTAGONIST",
			"\"You said you found the manifest. Where's my brother's shipment?\"",
			COLOR_GOLD
		)
	elif t >= 13.50 and t < 15.40:
		_set_subtitle(
			"ARIA BLAKE",
			"\"Downstairs in the TM Pick n Pay loading bay. Viper's already watching Speke Ave — move fast.\"",
			COLOR_TEAL_SPEAKER
		)
	else:
		_set_subtitle("", "")


func _set_subtitle(speaker: String, line: String, speaker_col: Color = COLOR_GOLD) -> void:
	var key: String = speaker + "|" + line
	if key == _active_subtitle_key:
		return
	_active_subtitle_key = key

	if _subtitle_panel == null or not is_instance_valid(_subtitle_panel):
		return

	if line.is_empty():
		_subtitle_panel.visible = false
		return

	_subtitle_speaker_label.text = speaker
	_subtitle_speaker_label.add_theme_color_override("font_color", speaker_col)
	_subtitle_body_label.text = line
	_subtitle_panel.visible = true


# =============================================================================
# SCENE RESOLUTION, STAGE ANCHORS & ANIMATION DRIVERS
# =============================================================================

func _resolve_scene_references() -> void:
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return

	if _player == null or not is_instance_valid(_player):
		var players: Array[Node] = tree.get_nodes_in_group("players")
		if not players.is_empty() and players[0] is Node3D:
			_player = players[0] as Node3D

	if _crowd_manager == null or not is_instance_valid(_crowd_manager):
		_crowd_manager = tree.root.find_child("V5NPCCrowdManager", true, false)

	if _missions_manager == null or not is_instance_valid(_missions_manager):
		_missions_manager = tree.root.find_child("V5HarareMissions", true, false)

	if _econet_shop == null or not is_instance_valid(_econet_shop):
		_econet_shop = tree.root.find_child("V5JoinaEconetShop", true, false)
		if _econet_shop == null:
			_econet_shop = tree.root.find_child("JoinaEconetShop", true, false)

	# Resolve Protagonist animation driver & ARP animator
	_player_anim_driver = null
	_player_arp_animator = null
	if _player != null and is_instance_valid(_player):
		if _player.has_method("get_animation_driver"):
			var drv_v: Variant = _player.call("get_animation_driver")
			if drv_v is Node and is_instance_valid(drv_v):
				_player_anim_driver = drv_v as Node
		if _player_anim_driver == null:
			_player_anim_driver = _player.get_node_or_null("AnimationDriver")
		if _player_anim_driver != null:
			var arp_v: Variant = _player_anim_driver.get("_arp_animator")
			if arp_v is Node and is_instance_valid(arp_v):
				_player_arp_animator = arp_v as Node
		if _player_arp_animator == null:
			for ch: Node in _player.find_children("*", "Node", true, false):
				if ch.has_method("update_animation") and ch.has_method("bind_skeleton"):
					_player_arp_animator = ch
					break

	# Resolve Aria Blake Hero NPC node & ARP animator
	_aria_node = null
	_aria_arp_animator = null
	if _crowd_manager != null and is_instance_valid(_crowd_manager) and _crowd_manager.has_method("get_hero_npc_node"):
		var a_v: Variant = _crowd_manager.call("get_hero_npc_node", ARIA_HERO_ID)
		if a_v is Node3D and is_instance_valid(a_v):
			_aria_node = a_v as Node3D
	if _aria_node != null:
		for ch: Node in _aria_node.find_children("*", "Node", true, false):
			if ch.has_method("update_animation") and ch.has_method("bind_skeleton"):
				_aria_arp_animator = ch
				break


func _compute_stage_anchors() -> void:
	# 1. Aria Blake anchor (live Hero NPC world position or canonical Joina Plaza spot)
	if _aria_node != null and is_instance_valid(_aria_node):
		_aria_anchor = _aria_node.global_position
	else:
		_aria_anchor = DEFAULT_ARIA_POS

	# 2. Econet Tech Shop anchor (live shop node if placed near Joina City, else canonical NW entrance)
	_econet_anchor = DEFAULT_ECONET_POS
	if _econet_shop != null and is_instance_valid(_econet_shop):
		var shop_pos: Vector3 = Vector3.ZERO
		if _econet_shop.has_method("get_shop_world_position"):
			var p_v: Variant = _econet_shop.call("get_shop_world_position")
			if p_v is Vector3:
				shop_pos = p_v as Vector3
		elif _econet_shop is Node3D:
			shop_pos = (_econet_shop as Node3D).global_position
		if shop_pos.length_squared() > 1.0 and shop_pos.distance_to(JOINA_WORLD_ORIGIN) < 85.0:
			_econet_anchor = shop_pos + Vector3(0.0, 1.35, 0.0)

	# Resolve live Econet open glass doorway entrance (front +Z corridor, never behind back wall)
	var econet_entrance: Vector3 = DEFAULT_ECONET_ENTRANCE_POS
	if _econet_shop != null and is_instance_valid(_econet_shop) and _econet_shop.has_method("get_shop_entrance_position"):
		var ent_v: Variant = _econet_shop.call("get_shop_entrance_position")
		if ent_v is Vector3:
			econet_entrance = ent_v as Vector3

	# 3. Protagonist V4 walk-in path: starts right outside the glowing Econet Tech Shop open
	#    glass doorway in the NW corridor and strides cleanly into the bright Ground Atrium to Aria Blake.
	var to_entrance: Vector3 = Vector3(econet_entrance.x - _aria_anchor.x, 0.0, econet_entrance.z - _aria_anchor.z)
	if to_entrance.length_squared() < 4.0:
		_hero_start_pos = DEFAULT_HERO_WALK_START
		_hero_stop_pos = DEFAULT_HERO_WALK_END
	else:
		var approach_dir: Vector3 = to_entrance.normalized()
		_hero_stop_pos = Vector3(
			_aria_anchor.x + approach_dir.x * 2.25,
			_aria_anchor.y,
			_aria_anchor.z + approach_dir.z * 2.25
		)
		# Start 7.2m from Aria along the unobstructed Econet -> Atrium corridor (always outside shop glass)
		var walk_span: float = minf(7.2, maxf(4.5, to_entrance.length() - 2.4))
		_hero_start_pos = Vector3(
			_aria_anchor.x + approach_dir.x * (2.25 + walk_span),
			_aria_anchor.y,
			_aria_anchor.z + approach_dir.z * (2.25 + walk_span)
		)

	# 4. Shot 1 Establishing Sweep: Upgraded Front Precinct (Centenary Footbridge, Jason Moyo /
	#    Julius Nyerere traffic & ordered pedestrians) -> NW Entrance -> Econet Tech Shop glass front
	_sweep_start_pos = DEFAULT_FOOTBRIDGE_SWEEP_START
	_sweep_end_pos = Vector3(econet_entrance.x - 1.5, _aria_anchor.y + 2.05, econet_entrance.z + 0.90)


func _drive_protagonist_animation(delta: float, state: String, planar_speed: float, snap_now: bool) -> void:
	if _player_anim_driver != null and is_instance_valid(_player_anim_driver):
		if _player_anim_driver.has_method("update_locomotion"):
			_player_anim_driver.call("update_locomotion", delta, state, planar_speed, 0.0, 0.0, 2.1, 6.2)
			return
	if _player_arp_animator != null and is_instance_valid(_player_arp_animator):
		if _player_arp_animator.has_method("update_locomotion") and state != "talk":
			_player_arp_animator.call("update_locomotion", delta, planar_speed, planar_speed > 0.05, false)
		elif _player_arp_animator.has_method("update_animation"):
			_player_arp_animator.call("update_animation", delta, state, planar_speed, 0.0, 0.0, 2.1, 6.2, snap_now)


func _drive_aria_fallback_animation(delta: float, state: String) -> void:
	# If V5NPCCrowdManager is already driving Aria via set_talking_npc, avoid double-ticking.
	if _crowd_manager != null and is_instance_valid(_crowd_manager) and _crowd_manager.is_processing():
		return
	if _aria_arp_animator != null and is_instance_valid(_aria_arp_animator):
		if _aria_arp_animator.has_method("update_animation"):
			_aria_arp_animator.call("update_animation", delta, state, 0.0, 0.0, 0.0, 2.1, 6.2, false)


func _face_node_toward(node: Node3D, target_world: Vector3, weight: float) -> void:
	if node == null or not is_instance_valid(node):
		return
	var diff: Vector3 = target_world - node.global_position
	diff.y = 0.0
	if diff.length_squared() < 0.0004:
		return
	var target_yaw: float = atan2(diff.x, diff.z)
	if weight >= 1.0:
		node.rotation.y = target_yaw
	else:
		node.rotation.y = lerp_angle(node.rotation.y, target_yaw, clampf(weight, 0.0, 1.0))


func _activate_mission_1() -> void:
	if _missions_manager == null or not is_instance_valid(_missions_manager):
		return
	if _missions_manager.has_method("set_active_mission"):
		var activated: bool = bool(_missions_manager.call("set_active_mission", MISSION_1_ID))
		if not activated and _missions_manager.has_method("get_active_mission_id"):
			var cur_id: String = str(_missions_manager.call("get_active_mission_id"))
			if cur_id.is_empty():
				_missions_manager.call("set_active_mission", "missing_manifest")


# =============================================================================
# V11 HARARE HIGHVELD CUTSCENE ATMOSPHERE & WARM INTERIOR COVE FILL RIG
# =============================================================================

func _apply_highveld_cutscene_atmosphere() -> void:
	_restore_highveld_cutscene_atmosphere()
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return

	# Gently calibrate active WorldEnvironment to ACES 0.88 + subtle Highveld horizon haze
	# (cached and restored 100% cleanly on stop_cutscene() so gameplay lighting is untouched)
	for node: Node in tree.root.find_children("*", "WorldEnvironment", true, false):
		if node is WorldEnvironment:
			var we: WorldEnvironment = node as WorldEnvironment
			if we.environment != null:
				var env: Environment = we.environment
				_cached_world_env = env
				_saved_env_state = {
					"tonemap_mode": env.tonemap_mode,
					"tonemap_exposure": env.tonemap_exposure,
					"fog_enabled": env.fog_enabled,
					"fog_light_color": env.fog_light_color,
					"fog_density": env.fog_density,
					"fog_sky_affect": env.fog_sky_affect,
				}
				env.tonemap_mode = Environment.TONE_MAPPER_ACES
				env.tonemap_exposure = minf(env.tonemap_exposure, HIGHVELD_EXPOSURE)
				env.fog_enabled = true
				env.fog_light_color = HIGHVELD_FOG_COLOR
				env.fog_density = HIGHVELD_FOG_DENSITY
				env.fog_sky_affect = HIGHVELD_FOG_SKY_AFFECT
				break

	# Warm balanced interior mall cove fill lights for Joina Atrium & Econet corridor
	_cove_lights_root = Node3D.new()
	_cove_lights_root.name = "V11CutsceneCoveLights"
	add_child(_cove_lights_root)

	var cove_specs: Array[Dictionary] = [
		{"pos": JOINA_WORLD_ORIGIN + Vector3(0.0, 4.2, 0.0), "color": Color(1.0, 0.94, 0.84), "energy": 0.65, "range": 22.0},
		{"pos": _econet_anchor + Vector3(0.0, 2.2, 3.2), "color": Color(0.96, 0.95, 0.92), "energy": 0.55, "range": 12.0},
		{"pos": _aria_anchor + Vector3(-1.2, 3.0, 0.8), "color": Color(1.0, 0.94, 0.85), "energy": 0.58, "range": 13.0},
	]
	for cs: Dictionary in cove_specs:
		var l := OmniLight3D.new()
		l.position = cs["pos"] as Vector3
		l.light_color = cs["color"] as Color
		l.light_energy = float(cs["energy"])
		l.omni_range = float(cs["range"])
		l.shadow_enabled = false
		_cove_lights_root.add_child(l)


func _restore_highveld_cutscene_atmosphere() -> void:
	if _cove_lights_root != null and is_instance_valid(_cove_lights_root):
		_cove_lights_root.queue_free()
	_cove_lights_root = null

	if _cached_world_env != null and not _saved_env_state.is_empty():
		_cached_world_env.tonemap_mode = int(_saved_env_state["tonemap_mode"]) as Environment.ToneMapper
		_cached_world_env.tonemap_exposure = float(_saved_env_state["tonemap_exposure"])
		_cached_world_env.fog_enabled = bool(_saved_env_state["fog_enabled"])
		_cached_world_env.fog_light_color = _saved_env_state["fog_light_color"] as Color
		_cached_world_env.fog_density = float(_saved_env_state["fog_density"])
		_cached_world_env.fog_sky_affect = float(_saved_env_state["fog_sky_affect"])
	_cached_world_env = null
	_saved_env_state.clear()


# =============================================================================
# CAMERA & GAMEPLAY HANDOFF
# =============================================================================

func _spawn_cutscene_camera() -> void:
	_previous_camera = _resolve_gameplay_camera()

	if _cutscene_camera != null and is_instance_valid(_cutscene_camera):
		_cutscene_camera.queue_free()

	_cutscene_camera = Camera3D.new()
	_cutscene_camera.name = "V5Mission1CutsceneCamera"
	_cutscene_camera.near = 0.08
	_cutscene_camera.far = 1400.0
	_cutscene_camera.fov = 50.0
	add_child(_cutscene_camera)
	_cutscene_camera.current = true


func _resolve_gameplay_camera() -> Camera3D:
	var vp: Viewport = get_viewport()
	if vp != null:
		var active_cam: Camera3D = vp.get_camera_3d()
		if active_cam != null and active_cam != _cutscene_camera:
			return active_cam

	if _player != null and is_instance_valid(_player):
		var cam_v: Variant = _player.get("camera")
		if cam_v is Camera3D and is_instance_valid(cam_v):
			return cam_v as Camera3D
		for ch: Node in _player.find_children("*", "Camera3D", true, false):
			if ch is Camera3D and ch != _cutscene_camera:
				return ch as Camera3D
	return null


func _apply_camera_pose(pos: Vector3, look_at_target: Vector3, fov_deg: float, handheld_amp: float) -> void:
	if _cutscene_camera == null or not is_instance_valid(_cutscene_camera):
		return
	# Subtle organic GTA-style handheld micro-drift
	var drift := Vector3(
		sin(_elapsed * 1.45) * handheld_amp,
		cos(_elapsed * 1.12) * handheld_amp * 0.75,
		sin(_elapsed * 0.92 + 1.1) * handheld_amp * 0.5
	)
	var final_pos: Vector3 = pos + drift
	_cutscene_camera.global_position = final_pos
	_cutscene_camera.fov = fov_deg
	if final_pos.distance_squared_to(look_at_target) > 0.0025:
		_cutscene_camera.look_at(look_at_target, Vector3.UP)


func _align_player_camera_for_handoff() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	# Align V5PlayerController orbit yaw behind the Protagonist so gameplay resumes smoothly
	var behind_yaw: float = _player.rotation.y + PI
	if _player.get("_cam_yaw") != null:
		_player.set("_cam_yaw", behind_yaw)
	if _player.get("_cam_pitch") != null:
		_player.set("_cam_pitch", -0.14)
	var rig_v: Variant = _player.get("camera_rig")
	if rig_v is Node3D and is_instance_valid(rig_v):
		var rig: Node3D = rig_v as Node3D
		rig.global_position = _player.global_position + Vector3(0.0, 1.55, 0.0)
		rig.rotation = Vector3(-0.14, behind_yaw, 0.0)


# =============================================================================
# HUD CLUTTER HIDING / RESTORATION
# =============================================================================

func _hide_external_hud_layers() -> void:
	_hidden_hud_layers.clear()
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return
	for node: Node in tree.root.find_children("*", "CanvasLayer", true, false):
		if node is CanvasLayer:
			var cl: CanvasLayer = node as CanvasLayer
			if cl == _ui_layer:
				continue
			if cl.visible:
				cl.visible = false
				_hidden_hud_layers.append(cl)


func _restore_external_hud_layers() -> void:
	for cl: CanvasLayer in _hidden_hud_layers:
		if cl != null and is_instance_valid(cl):
			cl.visible = true
	_hidden_hud_layers.clear()


# =============================================================================
# CINEMA OVERLAY UI (2.35:1 LETTERBOX, SUBTITLES & MISSION TITLE CARD)
# =============================================================================

func _ensure_ui() -> void:
	if _ui_layer != null and is_instance_valid(_ui_layer):
		return

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "V5Mission1CutsceneLayer"
	_ui_layer.layer = CUTSCENE_CANVAS_LAYER
	_ui_layer.visible = false
	add_child(_ui_layer)

	_ui_root = Control.new()
	_ui_root.name = "CutsceneRoot"
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_ui_root)

	# Full-screen opening fade rect
	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeRect"
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_ui_root.add_child(_fade_rect)

	# Mission Title Card Overlay (Shot 5: gold-on-black)
	_build_title_card_ui()

	# 2.35:1 Cinema Letterbox Bars (Top & Bottom)
	_top_bar = ColorRect.new()
	_top_bar.name = "LetterboxTop"
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.color = COLOR_BLACK
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_ui_root.add_child(_top_bar)

	_bottom_bar = ColorRect.new()
	_bottom_bar.name = "LetterboxBottom"
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_bar.color = COLOR_BLACK
	_bottom_bar.anchor_left = 0.0
	_bottom_bar.anchor_right = 1.0
	_bottom_bar.anchor_top = 1.0
	_bottom_bar.anchor_bottom = 1.0
	_ui_root.add_child(_bottom_bar)

	# Crisp Cinematic Subtitles (bottom-center above bottom bar)
	_build_subtitle_ui()

	# Subtle Skip Prompt tucked into bottom-right letterbox bar
	_skip_hint_label = Label.new()
	_skip_hint_label.name = "SkipHintLabel"
	_skip_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip_hint_label.text = "[SPACE / ESC] SKIP"
	_skip_hint_label.anchor_left = 1.0
	_skip_hint_label.anchor_right = 1.0
	_skip_hint_label.anchor_top = 1.0
	_skip_hint_label.anchor_bottom = 1.0
	_skip_hint_label.offset_left = -210.0
	_skip_hint_label.offset_right = -24.0
	_skip_hint_label.offset_top = -38.0
	_skip_hint_label.offset_bottom = -12.0
	_skip_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skip_hint_label.add_theme_font_size_override("font_size", 12)
	_skip_hint_label.add_theme_color_override("font_color", COLOR_HINT_TEXT)
	_ui_root.add_child(_skip_hint_label)


func _build_subtitle_ui() -> void:
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.name = "SubtitlePanel"
	_subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_panel.visible = false
	_subtitle_panel.anchor_left = 0.5
	_subtitle_panel.anchor_right = 0.5
	_subtitle_panel.anchor_top = 0.845
	_subtitle_panel.anchor_bottom = 0.845
	_subtitle_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_subtitle_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_subtitle_panel.custom_minimum_size = Vector2(540.0, 0.0)

	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_SUBTITLE_BG
	sb.border_color = COLOR_GOLD_SOFT
	sb.border_width_left = 3
	sb.border_width_top = 0
	sb.border_width_right = 0
	sb.border_width_bottom = 0
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_right = 6
	sb.corner_radius_bottom_left = 6
	sb.content_margin_left = 20.0
	sb.content_margin_right = 22.0
	sb.content_margin_top = 11.0
	sb.content_margin_bottom = 12.0
	_subtitle_panel.add_theme_stylebox_override("panel", sb)
	_ui_root.add_child(_subtitle_panel)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	_subtitle_panel.add_child(vbox)

	_subtitle_speaker_label = Label.new()
	_subtitle_speaker_label.name = "SpeakerLabel"
	_subtitle_speaker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_speaker_label.add_theme_font_size_override("font_size", 13)
	_subtitle_speaker_label.add_theme_color_override("font_color", COLOR_GOLD)
	vbox.add_child(_subtitle_speaker_label)

	_subtitle_body_label = Label.new()
	_subtitle_body_label.name = "BodyLabel"
	_subtitle_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_body_label.custom_minimum_size = Vector2(720.0, 0.0)
	_subtitle_body_label.add_theme_font_size_override("font_size", 19)
	_subtitle_body_label.add_theme_color_override("font_color", COLOR_SUBTITLE_TEXT)
	_subtitle_body_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_subtitle_body_label.add_theme_constant_override("shadow_offset_x", 1)
	_subtitle_body_label.add_theme_constant_override("shadow_offset_y", 2)
	vbox.add_child(_subtitle_body_label)


func _build_title_card_ui() -> void:
	_title_card_root = Control.new()
	_title_card_root.name = "MissionTitleCard"
	_title_card_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_card_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_card_root.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_title_card_root.visible = false
	_ui_root.add_child(_title_card_root)

	_title_card_bg = ColorRect.new()
	_title_card_bg.name = "TitleCardBackdrop"
	_title_card_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_card_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_card_bg.color = Color(0.01, 0.015, 0.025, 0.84)
	_title_card_root.add_child(_title_card_bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_card_root.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	center.add_child(vbox)

	_title_kicker_label = Label.new()
	_title_kicker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_kicker_label.text = "NO WAY HOME  •  HARARE"
	_title_kicker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_kicker_label.add_theme_font_size_override("font_size", 14)
	_title_kicker_label.add_theme_color_override("font_color", COLOR_GOLD_SOFT)
	vbox.add_child(_title_kicker_label)

	_title_main_label = Label.new()
	_title_main_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_main_label.text = "MISSION 01 — FIRST CONTACT AT JOINA"
	_title_main_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_main_label.add_theme_font_size_override("font_size", 34)
	_title_main_label.add_theme_color_override("font_color", COLOR_GOLD)
	_title_main_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_title_main_label.add_theme_constant_override("shadow_offset_x", 0)
	_title_main_label.add_theme_constant_override("shadow_offset_y", 3)
	vbox.add_child(_title_main_label)

	var line_holder := CenterContainer.new()
	line_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(line_holder)

	_title_accent_line = ColorRect.new()
	_title_accent_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_accent_line.custom_minimum_size = Vector2(280.0, 2.0)
	_title_accent_line.color = COLOR_GOLD
	line_holder.add_child(_title_accent_line)

	_title_location_label = Label.new()
	_title_location_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_location_label.text = "JOINA CITY MALL  •  JASON MOYO AVE"
	_title_location_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_location_label.add_theme_font_size_override("font_size", 13)
	_title_location_label.add_theme_color_override("font_color", Color(0.90, 0.88, 0.82, 0.88))
	vbox.add_child(_title_location_label)


func _set_letterbox_progress(progress: float) -> void:
	if _top_bar == null or _bottom_bar == null:
		return
	var target_frac: float = _compute_letterbox_bar_fraction()
	var frac: float = target_frac * clampf(progress, 0.0, 1.0)
	_top_bar.anchor_bottom = frac
	_bottom_bar.anchor_top = 1.0 - frac


func _compute_letterbox_bar_fraction() -> float:
	var vp: Viewport = get_viewport()
	if vp != null:
		var sz: Vector2 = vp.get_visible_rect().size
		if sz.x > 1.0 and sz.y > 1.0:
			var cur_aspect: float = sz.x / sz.y
			if cur_aspect < LETTERBOX_ASPECT:
				var desired_h_frac: float = cur_aspect / LETTERBOX_ASPECT
				return clampf((1.0 - desired_h_frac) * 0.5, LETTERBOX_MIN_FRAC, LETTERBOX_MAX_FRAC)
	return 0.122


func _set_fade_alpha(alpha: float) -> void:
	if _fade_rect == null or not is_instance_valid(_fade_rect):
		return
	var a: float = clampf(alpha, 0.0, 1.0)
	_fade_rect.color = Color(0.0, 0.0, 0.0, a)
	_fade_rect.visible = a > 0.003


func _set_title_card_alpha(alpha: float) -> void:
	if _title_card_root == null or not is_instance_valid(_title_card_root):
		return
	var a: float = clampf(alpha, 0.0, 1.0)
	_title_card_root.modulate = Color(1.0, 1.0, 1.0, a)
	_title_card_root.visible = a > 0.003


# =============================================================================
# MATH & INPUT UTILITIES
# =============================================================================

func _ease_out_cubic(x: float) -> float:
	var t: float = clampf(x, 0.0, 1.0)
	var inv: float = 1.0 - t
	return 1.0 - inv * inv * inv


func _ease_in_out_cubic(x: float) -> float:
	var t: float = clampf(x, 0.0, 1.0)
	if t < 0.5:
		return 4.0 * t * t * t
	var inv: float = -2.0 * t + 2.0
	return 1.0 - (inv * inv * inv) * 0.5


func _ease_in_out_quad(x: float) -> float:
	var t: float = clampf(x, 0.0, 1.0)
	if t < 0.5:
		return 2.0 * t * t
	var inv: float = -2.0 * t + 2.0
	return 1.0 - (inv * inv) * 0.5


func _is_text_input_focused() -> bool:
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var focus_owner: Control = vp.gui_get_focus_owner()
	return focus_owner is LineEdit or focus_owner is TextEdit


func _consume_input() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()
