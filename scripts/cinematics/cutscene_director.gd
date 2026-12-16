class_name CutsceneDirector
extends Node
## =============================================================================
## No Way Home — CutsceneDirector (P3-03)
## Cutscene & Camera Rail Director for Godot 4.3.
## Manages cinematic letterbox bars, scripted Camera3D dolly/pan/rail shots,
## hold-or-tap skip input, and DialogueManager synchronization.
## =============================================================================

signal cutscene_started(cutscene_id: String, shot_count: int)
signal shot_started(cutscene_id: String, shot_index: int, shot_id: String)
signal shot_finished(cutscene_id: String, shot_index: int, shot_id: String)
signal letterbox_changed(active: bool)
signal skip_progress_changed(progress: float)
signal dialogue_cue_triggered(shot_index: int, payload: Dictionary)
signal cutscene_skipped(cutscene_id: String, shot_index: int)
signal cutscene_finished(cutscene_id: String, was_skipped: bool)

enum State {
	IDLE,
	PLAYING,
	WAITING_DIALOGUE,
}

const DEFAULT_FOV := 55.0
const DEFAULT_SHOT_DURATION := 3.0
const SKIP_ACTION_FALLBACK := &"cutscene_skip"

@export_group("Camera & Rail")
@export var cutscene_camera: Camera3D
@export var default_rail: Path3D
@export var restore_previous_camera: bool = true

@export_group("Letterbox UI")
@export var letterbox_layer: CanvasLayer
@export var top_bar: ColorRect
@export var bottom_bar: ColorRect
@export var skip_prompt_label: Label
@export var subtitle_label: Label
@export_range(0.0, 0.25, 0.01) var letterbox_height_ratio: float = 0.12
@export_range(0.0, 2.0, 0.05) var letterbox_fade_duration: float = 0.45
@export var letterbox_color: Color = Color(0.0, 0.0, 0.0, 1.0)

@export_group("Skip Input")
@export var allow_skip: bool = true
@export var skip_action: StringName = &"ui_cancel"
@export_range(0.0, 3.0, 0.05) var skip_hold_duration: float = 0.85

@export_group("Dialogue Sync")
@export var dialogue_manager: Node

var _state: State = State.IDLE
var _active_cutscene_id: String = ""
var _shots: Array[Dictionary] = []
var _shot_index: int = -1
var _shot_elapsed: float = 0.0
var _shot_duration: float = DEFAULT_SHOT_DURATION
var _shot_dialogue_fired: bool = false
var _waiting_for_conversation: bool = false
var _waiting_timed_dialogue_remaining: float = 0.0
var _skip_hold_elapsed: float = 0.0
var _letterbox_active: bool = false
var _letterbox_tween: Tween
var _previous_camera: Camera3D
var _connected_dialogue_manager: Node


func _ready() -> void:
	_resolve_default_nodes()
	_ensure_letterbox_ui()
	_set_letterbox_immediate(false)
	if dialogue_manager != null:
		set_dialogue_manager(dialogue_manager)


func _exit_tree() -> void:
	_disconnect_dialogue_manager()


func _process(delta: float) -> void:
	if _state == State.IDLE:
		return

	if allow_skip:
		_process_skip_input(delta)
		if _state == State.IDLE:
			return

	if _waiting_timed_dialogue_remaining > 0.0:
		_waiting_timed_dialogue_remaining = maxf(0.0, _waiting_timed_dialogue_remaining - delta)

	if _shot_index < 0 or _shot_index >= _shots.size():
		_complete_cutscene(false)
		return

	var shot: Dictionary = _shots[_shot_index]
	_shot_elapsed += delta

	if not _shot_dialogue_fired:
		var dialogue_delay := maxf(0.0, float(shot.get("dialogue_delay", 0.0)))
		if _shot_elapsed >= dialogue_delay:
			_trigger_shot_dialogue(shot)

	var raw_t := 1.0 if _shot_duration <= 0.0001 else clampf(_shot_elapsed / _shot_duration, 0.0, 1.0)
	var eased_t := _apply_easing(raw_t, str(shot.get("ease_type", "ease_in_out")))
	_apply_camera_shot_pose(shot, eased_t)

	if raw_t >= 1.0:
		var hold_for_dialogue := bool(shot.get("hold_for_dialogue", false))
		var dialogue_busy := _is_synced_dialogue_busy()
		if hold_for_dialogue and dialogue_busy:
			_state = State.WAITING_DIALOGUE
		else:
			_finish_current_shot()


func play_cutscene(cutscene_id: String, shots: Array[Dictionary], show_bars: bool = true) -> bool:
	if shots.is_empty():
		push_warning("CutsceneDirector: Cannot play cutscene '%s' with empty shots array." % cutscene_id)
		return false

	_resolve_default_nodes()
	_ensure_letterbox_ui()

	if cutscene_camera == null:
		push_error("CutsceneDirector: No Camera3D assigned or found for cutscene '%s'." % cutscene_id)
		return false

	if _state != State.IDLE:
		stop_cutscene(false)

	var viewport := get_viewport()
	if viewport != null:
		var current_cam := viewport.get_camera_3d()
		if current_cam != null and current_cam != cutscene_camera:
			_previous_camera = current_cam

	_active_cutscene_id = cutscene_id
	_shots = shots.duplicate(true)
	_shot_index = -1
	_skip_hold_elapsed = 0.0
	_waiting_for_conversation = false
	_waiting_timed_dialogue_remaining = 0.0
	_state = State.PLAYING

	cutscene_camera.current = true
	if show_bars:
		show_letterbox(letterbox_fade_duration)
	_update_skip_prompt_ui(0.0, allow_skip)

	cutscene_started.emit(_active_cutscene_id, _shots.size())
	_advance_to_next_shot()
	return true


func stop_cutscene(hide_bars: bool = true) -> void:
	if _state == State.IDLE:
		return
	_complete_cutscene(false, hide_bars)


func skip_cutscene() -> void:
	if _state == State.IDLE or not allow_skip:
		return
	var skipped_id := _active_cutscene_id
	var skipped_shot := _shot_index
	if _connected_dialogue_manager != null and _connected_dialogue_manager.has_method("stop_conversation"):
		_connected_dialogue_manager.call("stop_conversation")
	cutscene_skipped.emit(skipped_id, skipped_shot)
	_complete_cutscene(true, true)


func is_playing() -> bool:
	return _state != State.IDLE


func get_active_cutscene_id() -> String:
	return _active_cutscene_id


func get_current_shot_index() -> int:
	return _shot_index


func set_dialogue_manager(manager: Node) -> void:
	_disconnect_dialogue_manager()
	dialogue_manager = manager
	_connected_dialogue_manager = manager
	if _connected_dialogue_manager == null:
		return
	if _connected_dialogue_manager.has_signal("subtitle_shown"):
		_connected_dialogue_manager.connect("subtitle_shown", _on_dialogue_subtitle_shown)
	if _connected_dialogue_manager.has_signal("subtitle_cleared"):
		_connected_dialogue_manager.connect("subtitle_cleared", _on_dialogue_subtitle_cleared)
	if _connected_dialogue_manager.has_signal("dialogue_ended"):
		_connected_dialogue_manager.connect("dialogue_ended", _on_dialogue_ended)


func show_letterbox(duration: float = -1.0) -> void:
	_ensure_letterbox_ui()
	if top_bar == null or bottom_bar == null:
		return
	var fade_time := letterbox_fade_duration if duration < 0.0 else duration
	_letterbox_active = true
	if letterbox_layer != null:
		letterbox_layer.visible = true

	if _letterbox_tween != null and _letterbox_tween.is_valid():
		_letterbox_tween.kill()

	var ratio := clampf(letterbox_height_ratio, 0.0, 0.25)
	if fade_time <= 0.0001:
		top_bar.anchor_bottom = ratio
		bottom_bar.anchor_top = 1.0 - ratio
	else:
		_letterbox_tween = create_tween()
		_letterbox_tween.set_parallel(true)
		_letterbox_tween.set_trans(Tween.TRANS_CUBIC)
		_letterbox_tween.set_ease(Tween.EASE_OUT)
		_letterbox_tween.tween_property(top_bar, "anchor_bottom", ratio, fade_time)
		_letterbox_tween.tween_property(bottom_bar, "anchor_top", 1.0 - ratio, fade_time)

	letterbox_changed.emit(true)


func hide_letterbox(duration: float = -1.0) -> void:
	_ensure_letterbox_ui()
	if top_bar == null or bottom_bar == null:
		return
	var fade_time := letterbox_fade_duration if duration < 0.0 else duration
	_letterbox_active = false

	if _letterbox_tween != null and _letterbox_tween.is_valid():
		_letterbox_tween.kill()

	if fade_time <= 0.0001:
		top_bar.anchor_bottom = 0.0
		bottom_bar.anchor_top = 1.0
		if letterbox_layer != null:
			letterbox_layer.visible = false
	else:
		_letterbox_tween = create_tween()
		_letterbox_tween.set_parallel(true)
		_letterbox_tween.set_trans(Tween.TRANS_CUBIC)
		_letterbox_tween.set_ease(Tween.EASE_IN_OUT)
		_letterbox_tween.tween_property(top_bar, "anchor_bottom", 0.0, fade_time)
		_letterbox_tween.tween_property(bottom_bar, "anchor_top", 1.0, fade_time)
		_letterbox_tween.chain().tween_callback(func() -> void:
			if not _letterbox_active and letterbox_layer != null:
				letterbox_layer.visible = false
		)

	letterbox_changed.emit(false)


static func create_shot(
	shot_id: String,
	start_pos: Vector3,
	end_pos: Vector3,
	look_at_start: Vector3,
	look_at_end: Vector3,
	duration: float = DEFAULT_SHOT_DURATION,
	options: Dictionary = {}
) -> Dictionary:
	var shot := {
		"id": shot_id,
		"start_pos": start_pos,
		"end_pos": end_pos,
		"look_at_start": look_at_start,
		"look_at_end": look_at_end,
		"duration": duration,
		"start_fov": DEFAULT_FOV,
		"end_fov": DEFAULT_FOV,
		"ease_type": "ease_in_out",
		"hold_for_dialogue": false,
		"dialogue_delay": 0.0,
	}
	for key in options.keys():
		shot[key] = options[key]
	return shot


static func build_harare_intro_sequence() -> Array[Dictionary]:
	return [
		create_shot(
			"cbd_skyline_dolly",
			Vector3(0.0, 14.0, 34.0),
			Vector3(8.0, 10.5, 22.0),
			Vector3(0.0, 4.0, 0.0),
			Vector3(2.0, 3.0, -4.0),
			4.0,
			{
				"start_fov": 58.0,
				"end_fov": 48.0,
				"dialogue_line": {
					"speaker": "munashe",
					"text": "Harare never sleeps when the rank is full.",
					"shona_gloss": "Harare hairare kana rank rizere.",
					"channel": "in_person",
					"duration": 3.4,
				},
			}
		),
		create_shot(
			"mbare_street_pan",
			Vector3(10.0, 3.2, 12.0),
			Vector3(-4.0, 2.8, 10.0),
			Vector3(0.0, 1.8, 0.0),
			Vector3(-6.0, 1.8, -2.0),
			3.5,
			{
				"control_pos": Vector3(3.0, 3.4, 15.0),
				"start_fov": 46.0,
				"end_fov": 42.0,
				"dialogue_delay": 0.3,
				"dialogue_line": {
					"speaker": "tariro",
					"text": "Stay sharp—ZRP set up a checkpoint past the traffic robots.",
					"shona_gloss": "Ngwarira—mapurisa aisa roadblock pamberi.",
					"channel": "radio",
					"duration": 3.2,
				},
			}
		),
	]


func _advance_to_next_shot() -> void:
	_shot_index += 1
	if _shot_index >= _shots.size():
		_complete_cutscene(false, true)
		return

	var shot: Dictionary = _shots[_shot_index]
	_shot_elapsed = 0.0
	_shot_duration = maxf(0.0, float(shot.get("duration", DEFAULT_SHOT_DURATION)))
	_shot_dialogue_fired = false
	_waiting_for_conversation = false
	_waiting_timed_dialogue_remaining = 0.0
	_state = State.PLAYING

	_apply_camera_shot_pose(shot, 0.0)
	var shot_id := str(shot.get("id", "shot_%d" % _shot_index))
	shot_started.emit(_active_cutscene_id, _shot_index, shot_id)


func _finish_current_shot() -> void:
	var shot: Dictionary = _shots[_shot_index]
	var shot_id := str(shot.get("id", "shot_%d" % _shot_index))
	shot_finished.emit(_active_cutscene_id, _shot_index, shot_id)
	_advance_to_next_shot()


func _complete_cutscene(was_skipped: bool, hide_bars: bool = true) -> void:
	var finished_id := _active_cutscene_id
	_state = State.IDLE
	_active_cutscene_id = ""
	_shots.clear()
	_shot_index = -1
	_shot_elapsed = 0.0
	_skip_hold_elapsed = 0.0
	_waiting_for_conversation = false
	_waiting_timed_dialogue_remaining = 0.0

	_update_skip_prompt_ui(0.0, false)
	if subtitle_label != null:
		subtitle_label.text = ""
		subtitle_label.visible = false

	if hide_bars:
		hide_letterbox(0.0 if was_skipped else letterbox_fade_duration)

	if restore_previous_camera and _previous_camera != null and is_instance_valid(_previous_camera):
		_previous_camera.current = true
	elif cutscene_camera != null:
		cutscene_camera.current = false
	_previous_camera = null

	cutscene_finished.emit(finished_id, was_skipped)


func _apply_camera_shot_pose(shot: Dictionary, t: float) -> void:
	if cutscene_camera == null:
		return

	var pos := _evaluate_shot_position(shot, t)
	cutscene_camera.global_position = pos

	var look_target: Variant = shot.get("look_at_target", null)
	var aim_point: Vector3
	if look_target is Node3D and is_instance_valid(look_target):
		aim_point = (look_target as Node3D).global_position
	else:
		var look_start: Vector3 = shot.get("look_at_start", Vector3.ZERO)
		var look_end: Vector3 = shot.get("look_at_end", look_start)
		aim_point = look_start.lerp(look_end, t)

	var to_target := aim_point - pos
	if to_target.length_squared() > 0.0001:
		var up_vec := Vector3.UP
		if absf(to_target.normalized().dot(up_vec)) > 0.999:
			up_vec = Vector3.FORWARD
		cutscene_camera.look_at(aim_point, up_vec)

	var roll_start := float(shot.get("roll_start_deg", 0.0))
	var roll_end := float(shot.get("roll_end_deg", roll_start))
	var roll_deg := lerpf(roll_start, roll_end, t)
	if not is_zero_approx(roll_deg):
		cutscene_camera.rotate_object_local(Vector3.BACK, deg_to_rad(roll_deg))

	var start_fov := float(shot.get("start_fov", DEFAULT_FOV))
	var end_fov := float(shot.get("end_fov", start_fov))
	cutscene_camera.fov = clampf(lerpf(start_fov, end_fov, t), 15.0, 120.0)


func _evaluate_shot_position(shot: Dictionary, t: float) -> Vector3:
	var rail: Path3D = shot.get("rail_path", null) as Path3D
	if rail == null and bool(shot.get("use_default_rail", false)):
		rail = default_rail
	if rail != null and rail.curve != null and rail.curve.get_baked_length() > 0.0:
		var start_ratio := clampf(float(shot.get("start_progress_ratio", 0.0)), 0.0, 1.0)
		var end_ratio := clampf(float(shot.get("end_progress_ratio", 1.0)), 0.0, 1.0)
		var sample_offset := lerpf(start_ratio, end_ratio, t) * rail.curve.get_baked_length()
		return rail.to_global(rail.curve.sample_baked(sample_offset, true))

	var start_pos: Vector3 = shot.get("start_pos", cutscene_camera.global_position)
	var end_pos: Vector3 = shot.get("end_pos", start_pos)
	if shot.has("control_pos") and shot["control_pos"] is Vector3:
		var ctrl: Vector3 = shot["control_pos"]
		var inv_t := 1.0 - t
		return (inv_t * inv_t) * start_pos + (2.0 * inv_t * t) * ctrl + (t * t) * end_pos
	return start_pos.lerp(end_pos, t)


func _trigger_shot_dialogue(shot: Dictionary) -> void:
	_shot_dialogue_fired = true

	var conv_id := str(shot.get("dialogue_conversation_id", ""))
	if conv_id != "":
		var start_node := str(shot.get("dialogue_start_node", ""))
		var payload := {
			"type": "conversation",
			"conversation_id": conv_id,
			"start_node": start_node,
		}
		dialogue_cue_triggered.emit(_shot_index, payload)
		if _connected_dialogue_manager != null and _connected_dialogue_manager.has_method("start_conversation"):
			var started := bool(_connected_dialogue_manager.call("start_conversation", conv_id, start_node))
			if started:
				_waiting_for_conversation = true
		return

	if shot.has("dialogue_line") and typeof(shot["dialogue_line"]) == TYPE_DICTIONARY:
		var line: Dictionary = shot["dialogue_line"]
		var speaker := str(line.get("speaker", ""))
		var text := str(line.get("text", ""))
		var channel := str(line.get("channel", "in_person"))
		var duration := float(line.get("duration", 0.0))
		var shona_gloss := str(line.get("shona_gloss", ""))
		dialogue_cue_triggered.emit(_shot_index, line)
		if duration > 0.0:
			_waiting_timed_dialogue_remaining = duration
		if _connected_dialogue_manager != null and _connected_dialogue_manager.has_method("play_timed_line"):
			_connected_dialogue_manager.call("play_timed_line", speaker, text, channel, duration, shona_gloss, true)
		else:
			_display_local_subtitle(speaker, text, shona_gloss)


func _is_synced_dialogue_busy() -> bool:
	if _waiting_for_conversation:
		if _connected_dialogue_manager != null and _connected_dialogue_manager.has_method("is_active"):
			if bool(_connected_dialogue_manager.call("is_active")):
				return true
		_waiting_for_conversation = false
	return _waiting_timed_dialogue_remaining > 0.0


func _process_skip_input(delta: float) -> void:
	var pressed := _is_skip_input_pressed()
	if not pressed:
		if _skip_hold_elapsed > 0.0:
			_skip_hold_elapsed = 0.0
			skip_progress_changed.emit(0.0)
			_update_skip_prompt_ui(0.0, true)
		return

	if skip_hold_duration <= 0.0001:
		skip_progress_changed.emit(1.0)
		skip_cutscene()
		return

	_skip_hold_elapsed += delta
	var progress := clampf(_skip_hold_elapsed / skip_hold_duration, 0.0, 1.0)
	skip_progress_changed.emit(progress)
	_update_skip_prompt_ui(progress, true)
	if progress >= 1.0:
		skip_cutscene()


func _is_skip_input_pressed() -> bool:
	if skip_action != &"" and InputMap.has_action(skip_action) and Input.is_action_pressed(skip_action):
		return true
	if InputMap.has_action(SKIP_ACTION_FALLBACK) and Input.is_action_pressed(SKIP_ACTION_FALLBACK):
		return true
	return Input.is_key_pressed(KEY_ESCAPE)


func _apply_easing(t: float, ease_type: String) -> float:
	match ease_type:
		"linear":
			return t
		"ease_in":
			return t * t * t
		"ease_out":
			var inv := 1.0 - t
			return 1.0 - inv * inv * inv
		_:
			return t * t * (3.0 - 2.0 * t)


func _resolve_default_nodes() -> void:
	if cutscene_camera == null:
		cutscene_camera = get_node_or_null("../CutsceneCamera") as Camera3D
		if cutscene_camera == null:
			cutscene_camera = get_node_or_null("CutsceneCamera") as Camera3D
	if default_rail == null:
		default_rail = get_node_or_null("../CameraRail") as Path3D
		if default_rail == null:
			default_rail = get_node_or_null("CameraRail") as Path3D


func _ensure_letterbox_ui() -> void:
	if letterbox_layer == null:
		letterbox_layer = get_node_or_null("../LetterboxLayer") as CanvasLayer
		if letterbox_layer == null:
			letterbox_layer = CanvasLayer.new()
			letterbox_layer.name = "LetterboxLayer"
			letterbox_layer.layer = 20
			add_child(letterbox_layer)

	if top_bar == null:
		top_bar = letterbox_layer.get_node_or_null("TopBar") as ColorRect
		if top_bar == null:
			top_bar = ColorRect.new()
			top_bar.name = "TopBar"
			top_bar.color = letterbox_color
			top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top_bar.anchor_left = 0.0
			top_bar.anchor_top = 0.0
			top_bar.anchor_right = 1.0
			top_bar.anchor_bottom = 0.0
			letterbox_layer.add_child(top_bar)

	if bottom_bar == null:
		bottom_bar = letterbox_layer.get_node_or_null("BottomBar") as ColorRect
		if bottom_bar == null:
			bottom_bar = ColorRect.new()
			bottom_bar.name = "BottomBar"
			bottom_bar.color = letterbox_color
			bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bottom_bar.anchor_left = 0.0
			bottom_bar.anchor_top = 1.0
			bottom_bar.anchor_right = 1.0
			bottom_bar.anchor_bottom = 1.0
			letterbox_layer.add_child(bottom_bar)

	if skip_prompt_label == null:
		skip_prompt_label = letterbox_layer.get_node_or_null("SkipPromptLabel") as Label

	if subtitle_label == null:
		subtitle_label = letterbox_layer.get_node_or_null("SubtitleLabel") as Label


func _set_letterbox_immediate(active: bool) -> void:
	_letterbox_active = active
	var ratio := clampf(letterbox_height_ratio, 0.0, 0.25) if active else 0.0
	if top_bar != null:
		top_bar.color = letterbox_color
		top_bar.anchor_bottom = ratio
	if bottom_bar != null:
		bottom_bar.color = letterbox_color
		bottom_bar.anchor_top = 1.0 - ratio
	if letterbox_layer != null:
		letterbox_layer.visible = active


func _update_skip_prompt_ui(progress: float, visible_flag: bool) -> void:
	if skip_prompt_label == null:
		return
	skip_prompt_label.visible = visible_flag
	if not visible_flag:
		return
	if skip_hold_duration <= 0.0001:
		skip_prompt_label.text = "[ESC] Skip"
	elif progress > 0.0:
		skip_prompt_label.text = "Skipping... %d%%" % int(round(progress * 100.0))
	else:
		skip_prompt_label.text = "Hold [ESC] to Skip"


func _display_local_subtitle(speaker: String, text: String, shona_gloss: String) -> void:
	if subtitle_label == null:
		return
	if text == "":
		subtitle_label.text = ""
		subtitle_label.visible = false
		return
	var prefix := "%s: " % speaker.capitalize() if speaker != "" else ""
	var line_text := "%s%s" % [prefix, text]
	if shona_gloss != "":
		line_text += "\n(%s)" % shona_gloss
	subtitle_label.text = line_text
	subtitle_label.visible = true


func _disconnect_dialogue_manager() -> void:
	if _connected_dialogue_manager == null or not is_instance_valid(_connected_dialogue_manager):
		_connected_dialogue_manager = null
		return
	if _connected_dialogue_manager.is_connected("subtitle_shown", _on_dialogue_subtitle_shown):
		_connected_dialogue_manager.disconnect("subtitle_shown", _on_dialogue_subtitle_shown)
	if _connected_dialogue_manager.is_connected("subtitle_cleared", _on_dialogue_subtitle_cleared):
		_connected_dialogue_manager.disconnect("subtitle_cleared", _on_dialogue_subtitle_cleared)
	if _connected_dialogue_manager.is_connected("dialogue_ended", _on_dialogue_ended):
		_connected_dialogue_manager.disconnect("dialogue_ended", _on_dialogue_ended)
	_connected_dialogue_manager = null


func _on_dialogue_subtitle_shown(
	speaker: String,
	text: String,
	shona_gloss: String,
	_channel: String,
	_duration: float
) -> void:
	if _state != State.IDLE:
		_display_local_subtitle(speaker, text, shona_gloss)


func _on_dialogue_subtitle_cleared() -> void:
	if subtitle_label != null:
		subtitle_label.text = ""
		subtitle_label.visible = false


func _on_dialogue_ended(_conversation_id: String, _mission_id: String) -> void:
	_waiting_for_conversation = false
	if _state == State.WAITING_DIALOGUE and not _is_synced_dialogue_busy():
		_finish_current_shot()
