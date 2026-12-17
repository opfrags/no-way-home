class_name V5PhotoMode
extends Node
## Wave 3 Agent 3 — Harare Photo Mode & Cinematic Camera Engineer for "No Way Home" (Harare, Zimbabwe).
## Provides an instant cinematic free-fly Photo Mode anywhere in Harare CBD & Joina City:
##   - [P]           Toggle Photo Mode on/off (locks player input & spawns smooth free-fly Camera3D)
##   - WASD + Q/E    Smooth free-fly movement (Shift = fast aerial sweep, Ctrl = fine framing)
##   - RMB Drag      Smooth cinematic look
##   - Mouse Wheel   Smooth FOV zoom (25° – 90°)
##   - [H]           Hide/Show Photo Mode HUD & external gameplay HUD layers
##   - [F12]/[Space] Capture crisp HUD-free PNG to user://screenshots/harare_photo_<timestamp>.png
##                   with camera-shutter flash & confirmation toast.

signal photo_mode_toggled(active: bool)
signal screenshot_saved(path: String)

const SCREENSHOT_DIR: String = "user://screenshots"
const MIN_FOV: float = 25.0
const MAX_FOV: float = 90.0
const FOV_STEP: float = 3.5
const DEFAULT_FOV: float = 65.0

const MOVE_SPEED: float = 10.0
const FAST_MULTIPLIER: float = 2.8
const SLOW_MULTIPLIER: float = 0.35
const MOVE_SMOOTHING: float = 10.0
const LOOK_SENSITIVITY: float = 0.0028
const LOOK_SMOOTHING: float = 16.0
const FOV_SMOOTHING: float = 12.0
const MAX_PITCH_RAD: float = 1.4835298641951802 # 85 degrees

const FLASH_IN_DURATION: float = 0.04
const FLASH_OUT_DURATION: float = 0.26
const TOAST_TOTAL_DURATION: float = 2.8
const TOAST_FADE_IN: float = 0.16
const TOAST_FADE_OUT: float = 0.30

const HUD_LAYER_ORDER: int = 105
const FX_LAYER_ORDER: int = 110

var _player: Node3D = null
var _active: bool = false
var _hud_hidden: bool = false
var _capturing: bool = false

var _photo_camera: Camera3D = null
var _previous_camera: Camera3D = null
var _previous_input_locked: bool = false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE

var _rmb_looking: bool = false
var _velocity: Vector3 = Vector3.ZERO
var _target_yaw: float = 0.0
var _target_pitch: float = 0.0
var _current_yaw: float = 0.0
var _current_pitch: float = 0.0
var _target_fov: float = DEFAULT_FOV

## External CanvasLayers temporarily hidden when user presses [H] in Photo Mode.
var _hidden_external_layers: Array[CanvasLayer] = []

## UI nodes
var _hud_layer: CanvasLayer = null
var _hud_root: Control = null
var _hud_fov_label: Label = null
var _hud_status_label: Label = null

var _fx_layer: CanvasLayer = null
var _shutter_flash: ColorRect = null
var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _flash_tween: Tween = null
var _toast_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_ensure_ui()


func _exit_tree() -> void:
	if _active:
		exit_photo_mode()


## Public API: binds Photo Mode to the player controller node.
func setup(p_player: Node3D) -> void:
	_player = p_player
	_ensure_ui()


func is_active() -> bool:
	return _active


func is_hud_hidden() -> bool:
	return _hud_hidden


func toggle_photo_mode() -> void:
	if _active:
		exit_photo_mode()
	else:
		enter_photo_mode()


func enter_photo_mode() -> void:
	if _active:
		return
	if _is_dialogue_blocking():
		return

	_ensure_ui()
	_active = true
	_hud_hidden = false
	_rmb_looking = false
	_velocity = Vector3.ZERO

	# Lock player movement cleanly
	_previous_input_locked = false
	if _player != null and is_instance_valid(_player):
		if _player.has_method("is_input_locked"):
			_previous_input_locked = bool(_player.call("is_input_locked"))
		if _player.has_method("set_input_locked"):
			_player.call("set_input_locked", true)

	# Save previous mouse mode and show cursor for Photo Mode framing
	_previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# Spawn cinematic free-fly Camera3D matching the active gameplay camera
	_spawn_photo_camera()

	# Show Photo Mode HUD
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.visible = true
	if _hud_root != null and is_instance_valid(_hud_root):
		_hud_root.visible = true
	_update_hud_readout()

	set_process(true)
	photo_mode_toggled.emit(true)


func exit_photo_mode() -> void:
	if not _active:
		return

	_active = false
	_rmb_looking = false
	_velocity = Vector3.ZERO
	set_process(false)

	# Restore any external HUD layers hidden via [H]
	_restore_external_hud_layers()
	_hud_hidden = false

	# Hide Photo Mode HUD
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.visible = false

	# Restore previous gameplay camera & free photo camera
	if _previous_camera != null and is_instance_valid(_previous_camera):
		_previous_camera.current = true
	_previous_camera = null

	if _photo_camera != null and is_instance_valid(_photo_camera):
		_photo_camera.current = false
		_photo_camera.queue_free()
	_photo_camera = null

	# Restore player input lock & mouse mode
	if _player != null and is_instance_valid(_player):
		if _player.has_method("set_input_locked"):
			_player.call("set_input_locked", _previous_input_locked)
	Input.mouse_mode = _previous_mouse_mode

	photo_mode_toggled.emit(false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if not key_ev.pressed or key_ev.echo:
			return
		if _is_text_input_focused():
			return

		if key_ev.keycode == KEY_P:
			toggle_photo_mode()
			_consume_input()
			return

		if not _active:
			return

		if key_ev.keycode == KEY_ESCAPE:
			exit_photo_mode()
			_consume_input()
			return
		elif key_ev.keycode == KEY_H:
			_toggle_hud_visibility()
			_consume_input()
			return
		elif key_ev.keycode == KEY_F12 or key_ev.keycode == KEY_SPACE:
			if not _capturing:
				capture_screenshot()
			_consume_input()
			return
		return

	if not _active:
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_looking = mb.pressed
			if _rmb_looking:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_consume_input()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_target_fov = clampf(_target_fov - FOV_STEP, MIN_FOV, MAX_FOV)
			_update_hud_readout()
			_consume_input()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_fov = clampf(_target_fov + FOV_STEP, MIN_FOV, MAX_FOV)
			_update_hud_readout()
			_consume_input()
	elif event is InputEventMouseMotion:
		if _rmb_looking:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			_target_yaw -= mm.relative.x * LOOK_SENSITIVITY
			_target_pitch = clampf(
				_target_pitch - mm.relative.y * LOOK_SENSITIVITY,
				-MAX_PITCH_RAD,
				MAX_PITCH_RAD
			)
			_consume_input()


func _process(delta: float) -> void:
	if not _active or _photo_camera == null or not is_instance_valid(_photo_camera):
		return

	# Smooth rotation interpolation
	var rot_weight: float = 1.0 - exp(-LOOK_SMOOTHING * delta)
	_current_yaw = lerpf(_current_yaw, _target_yaw, rot_weight)
	_current_pitch = lerpf(_current_pitch, _target_pitch, rot_weight)
	_photo_camera.global_basis = Basis.from_euler(
		Vector3(_current_pitch, _current_yaw, 0.0),
		EULER_ORDER_YXZ
	)

	# Smooth FOV interpolation (25°–90°)
	var fov_weight: float = 1.0 - exp(-FOV_SMOOTHING * delta)
	_photo_camera.fov = lerpf(_photo_camera.fov, _target_fov, fov_weight)

	# WASD + Q/E smooth free-fly movement
	var input_dir: Vector3 = Vector3.ZERO
	if Input.is_key_pressed(KEY_W):
		input_dir.z -= 1.0
	if Input.is_key_pressed(KEY_S):
		input_dir.z += 1.0
	if Input.is_key_pressed(KEY_A):
		input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		input_dir.x += 1.0

	var vertical_input: float = 0.0
	if Input.is_key_pressed(KEY_E):
		vertical_input += 1.0
	if Input.is_key_pressed(KEY_Q):
		vertical_input -= 1.0

	var cam_basis: Basis = _photo_camera.global_basis
	var wish_dir: Vector3 = (cam_basis.x * input_dir.x) + (cam_basis.z * input_dir.z) + (Vector3.UP * vertical_input)
	if wish_dir.length_squared() > 1.0:
		wish_dir = wish_dir.normalized()

	var speed: float = MOVE_SPEED
	if Input.is_key_pressed(KEY_SHIFT):
		speed *= FAST_MULTIPLIER
	elif Input.is_key_pressed(KEY_CTRL):
		speed *= SLOW_MULTIPLIER

	var target_velocity: Vector3 = wish_dir * speed
	var move_weight: float = 1.0 - exp(-MOVE_SMOOTHING * delta)
	_velocity = _velocity.lerp(target_velocity, move_weight)
	_photo_camera.global_position += _velocity * delta


# -----------------------------------------------------------------------------
# Camera Spawning
# -----------------------------------------------------------------------------
func _spawn_photo_camera() -> void:
	var source_cam: Camera3D = _resolve_gameplay_camera()
	_previous_camera = source_cam

	_photo_camera = Camera3D.new()
	_photo_camera.name = "V5PhotoModeCamera"
	_photo_camera.process_mode = Node.PROCESS_MODE_ALWAYS

	var tree: SceneTree = get_tree()
	var parent_node: Node = tree.current_scene if tree != null else null
	if parent_node == null:
		parent_node = self
	parent_node.add_child(_photo_camera)

	if source_cam != null and is_instance_valid(source_cam):
		_photo_camera.global_transform = source_cam.global_transform
		_photo_camera.near = source_cam.near
		_photo_camera.far = source_cam.far
		_photo_camera.cull_mask = source_cam.cull_mask
		_photo_camera.attributes = source_cam.attributes
		_photo_camera.environment = source_cam.environment
		_target_fov = clampf(source_cam.fov, MIN_FOV, MAX_FOV)
		_photo_camera.fov = _target_fov
	else:
		var fallback_pos: Vector3 = Vector3(0.0, 2.0, 4.0)
		if _player != null and is_instance_valid(_player):
			fallback_pos = _player.global_position + Vector3(0.0, 1.8, 3.2)
		_photo_camera.global_position = fallback_pos
		_target_fov = DEFAULT_FOV
		_photo_camera.fov = DEFAULT_FOV

	var euler: Vector3 = _photo_camera.global_basis.get_euler(EULER_ORDER_YXZ)
	_current_yaw = euler.y
	_target_yaw = euler.y
	_current_pitch = clampf(euler.x, -MAX_PITCH_RAD, MAX_PITCH_RAD)
	_target_pitch = _current_pitch
	_photo_camera.global_basis = Basis.from_euler(
		Vector3(_current_pitch, _current_yaw, 0.0),
		EULER_ORDER_YXZ
	)

	_photo_camera.current = true


func _resolve_gameplay_camera() -> Camera3D:
	var vp: Viewport = get_viewport()
	if vp != null:
		var active_cam: Camera3D = vp.get_camera_3d()
		if active_cam != null and active_cam != _photo_camera:
			return active_cam

	if _player != null and is_instance_valid(_player):
		var cam_prop: Variant = _player.get("camera")
		if cam_prop is Camera3D and is_instance_valid(cam_prop):
			return cam_prop as Camera3D
		for child: Node in _player.find_children("*", "Camera3D", true, false):
			if child is Camera3D and child != _photo_camera:
				return child as Camera3D

	return null


# -----------------------------------------------------------------------------
# HUD Visibility Toggle ([H])
# -----------------------------------------------------------------------------
func _toggle_hud_visibility() -> void:
	_hud_hidden = not _hud_hidden
	if _hud_root != null and is_instance_valid(_hud_root):
		_hud_root.visible = not _hud_hidden

	if _hud_hidden:
		_hide_external_hud_layers()
	else:
		_restore_external_hud_layers()
		_update_hud_readout()


func _hide_external_hud_layers() -> void:
	_hidden_external_layers.clear()
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return
	var root: Node = tree.root
	for node: Node in root.find_children("*", "CanvasLayer", true, false):
		if node is CanvasLayer:
			var cl: CanvasLayer = node as CanvasLayer
			if cl == _hud_layer or cl == _fx_layer:
				continue
			if cl.visible:
				cl.visible = false
				_hidden_external_layers.append(cl)


func _restore_external_hud_layers() -> void:
	for cl: CanvasLayer in _hidden_external_layers:
		if cl != null and is_instance_valid(cl):
			cl.visible = true
	_hidden_external_layers.clear()


# -----------------------------------------------------------------------------
# Screenshot Capture ([F12] / [Space])
# -----------------------------------------------------------------------------
func capture_screenshot() -> String:
	if _capturing or not is_inside_tree():
		return ""
	_capturing = true

	var abs_dir: String = ProjectSettings.globalize_path(SCREENSHOT_DIR)
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(abs_dir)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		_capturing = false
		_show_toast("Screenshot folder error (%d)" % int(mk_err), true)
		return ""

	var filename: String = _build_screenshot_filename()
	var user_path: String = "%s/%s" % [SCREENSHOT_DIR, filename]
	var abs_path: String = "%s/%s" % [abs_dir, filename]

	# Temporarily hide Photo Mode HUD & FX so the captured PNG is 100% clean
	var hud_was_visible: bool = _hud_layer != null and is_instance_valid(_hud_layer) and _hud_layer.visible
	var fx_was_visible: bool = _fx_layer != null and is_instance_valid(_fx_layer) and _fx_layer.visible
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.visible = false
	if _fx_layer != null and is_instance_valid(_fx_layer):
		_fx_layer.visible = false

	await RenderingServer.frame_post_draw

	var vp: Viewport = get_viewport()
	var img: Image = null
	if vp != null and vp.get_texture() != null:
		img = vp.get_texture().get_image()

	# Restore layers before triggering shutter flash & toast
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.visible = hud_was_visible and _active
	if _fx_layer != null and is_instance_valid(_fx_layer):
		_fx_layer.visible = fx_was_visible

	if img == null or img.is_empty():
		_capturing = false
		_show_toast("Capture skipped (no viewport image)", true)
		return ""

	var save_err: Error = img.save_png(abs_path)
	_capturing = false
	if save_err != OK:
		_show_toast("Failed to save PNG (%d)" % int(save_err), true)
		return ""

	_play_shutter_flash()
	_show_toast("Saved: %s" % user_path, false)
	screenshot_saved.emit(user_path)
	return user_path


func _build_screenshot_filename() -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var year: int = int(dt.get("year", 2026))
	var month: int = int(dt.get("month", 1))
	var day: int = int(dt.get("day", 1))
	var hour: int = int(dt.get("hour", 0))
	var minute: int = int(dt.get("minute", 0))
	var second: int = int(dt.get("second", 0))
	var msec: int = Time.get_ticks_msec() % 1000
	return "harare_photo_%04d%02d%02d_%02d%02d%02d_%03d.png" % [
		year, month, day, hour, minute, second, msec
	]


# -----------------------------------------------------------------------------
# Photo Mode HUD, Camera-Shutter Flash & Toast UI
# -----------------------------------------------------------------------------
func _ensure_ui() -> void:
	_ensure_hud_ui()
	_ensure_fx_ui()


func _ensure_hud_ui() -> void:
	if _hud_layer != null and is_instance_valid(_hud_layer):
		return

	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "V5PhotoModeHUDLayer"
	_hud_layer.layer = HUD_LAYER_ORDER
	_hud_layer.visible = false
	add_child(_hud_layer)

	_hud_root = Control.new()
	_hud_root.name = "PhotoModeHUDRoot"
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_hud_root)

	# Subtle cinematic viewfinder corner brackets
	_add_viewfinder_corners(_hud_root)

	# Top-left mode badge
	var badge_panel := PanelContainer.new()
	badge_panel.name = "PhotoModeBadge"
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.anchor_left = 0.0
	badge_panel.anchor_top = 0.0
	badge_panel.offset_left = 28.0
	badge_panel.offset_top = 24.0
	badge_panel.add_theme_stylebox_override("panel", _make_glass_stylebox(Color(0.92, 0.78, 0.46, 0.85)))
	_hud_root.add_child(badge_panel)

	var badge_hbox := HBoxContainer.new()
	badge_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_hbox.add_theme_constant_override("separation", 10)
	badge_panel.add_child(badge_hbox)

	var rec_dot := ColorRect.new()
	rec_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rec_dot.custom_minimum_size = Vector2(9.0, 9.0)
	rec_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rec_dot.color = Color(0.94, 0.76, 0.34, 1.0)
	badge_hbox.add_child(rec_dot)

	_hud_status_label = Label.new()
	_hud_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_status_label.text = "HARARE PHOTO MODE"
	_hud_status_label.add_theme_font_size_override("font_size", 14)
	_hud_status_label.add_theme_color_override("font_color", Color(0.97, 0.96, 0.93, 1.0))
	badge_hbox.add_child(_hud_status_label)

	_hud_fov_label = Label.new()
	_hud_fov_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_fov_label.text = "FOV 65°"
	_hud_fov_label.add_theme_font_size_override("font_size", 13)
	_hud_fov_label.add_theme_color_override("font_color", Color(0.92, 0.78, 0.46, 0.95))
	badge_hbox.add_child(_hud_fov_label)

	# Bottom-center controls bar
	var bar_panel := PanelContainer.new()
	bar_panel.name = "PhotoModeControlsBar"
	bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_panel.anchor_left = 0.5
	bar_panel.anchor_top = 1.0
	bar_panel.anchor_right = 0.5
	bar_panel.anchor_bottom = 1.0
	bar_panel.offset_bottom = -24.0
	bar_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar_panel.add_theme_stylebox_override("panel", _make_glass_stylebox(Color(0.85, 0.78, 0.62, 0.65)))
	_hud_root.add_child(bar_panel)

	var controls_label := Label.new()
	controls_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_label.text = "[WASD / Q E] Fly   •   [Shift] Fast   •   [RMB] Look   •   [Scroll] FOV   •   [H] Hide HUD   •   [F12 / Space] Snap   •   [P] Exit"
	controls_label.add_theme_font_size_override("font_size", 13)
	controls_label.add_theme_color_override("font_color", Color(0.93, 0.93, 0.91, 0.95))
	bar_panel.add_child(controls_label)


func _add_viewfinder_corners(parent: Control) -> void:
	var corner_color := Color(0.94, 0.84, 0.58, 0.42)
	var thickness: float = 2.0
	var length: float = 22.0
	var margin: float = 16.0

	var corners: Array[Dictionary] = [
		{"al": 0.0, "at": 0.0, "dx": 1.0, "dy": 1.0},
		{"al": 1.0, "at": 0.0, "dx": -1.0, "dy": 1.0},
		{"al": 0.0, "at": 1.0, "dx": 1.0, "dy": -1.0},
		{"al": 1.0, "at": 1.0, "dx": -1.0, "dy": -1.0},
	]
	for spec: Dictionary in corners:
		var al: float = float(spec["al"])
		var at: float = float(spec["at"])
		var dx: float = float(spec["dx"])
		var dy: float = float(spec["dy"])

		var h_bar := ColorRect.new()
		h_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h_bar.color = corner_color
		h_bar.anchor_left = al
		h_bar.anchor_right = al
		h_bar.anchor_top = at
		h_bar.anchor_bottom = at
		h_bar.offset_left = margin if dx > 0.0 else -(margin + length)
		h_bar.offset_right = (margin + length) if dx > 0.0 else -margin
		h_bar.offset_top = margin if dy > 0.0 else -(margin + thickness)
		h_bar.offset_bottom = (margin + thickness) if dy > 0.0 else -margin
		parent.add_child(h_bar)

		var v_bar := ColorRect.new()
		v_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v_bar.color = corner_color
		v_bar.anchor_left = al
		v_bar.anchor_right = al
		v_bar.anchor_top = at
		v_bar.anchor_bottom = at
		v_bar.offset_left = margin if dx > 0.0 else -(margin + thickness)
		v_bar.offset_right = (margin + thickness) if dx > 0.0 else -margin
		v_bar.offset_top = margin if dy > 0.0 else -(margin + length)
		v_bar.offset_bottom = (margin + length) if dy > 0.0 else -margin
		parent.add_child(v_bar)


func _ensure_fx_ui() -> void:
	if _fx_layer != null and is_instance_valid(_fx_layer):
		return

	_fx_layer = CanvasLayer.new()
	_fx_layer.name = "V5PhotoModeFXLayer"
	_fx_layer.layer = FX_LAYER_ORDER
	add_child(_fx_layer)

	# Full-screen camera-shutter flash overlay
	_shutter_flash = ColorRect.new()
	_shutter_flash.name = "PhotoShutterFlash"
	_shutter_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shutter_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shutter_flash.color = Color(1.0, 0.99, 0.96, 0.0)
	_shutter_flash.visible = false
	_fx_layer.add_child(_shutter_flash)

	# Bottom-right screenshot toast notification
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "PhotoToastPanel"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.anchor_left = 1.0
	_toast_panel.anchor_top = 1.0
	_toast_panel.anchor_right = 1.0
	_toast_panel.anchor_bottom = 1.0
	_toast_panel.offset_right = -24.0
	_toast_panel.offset_bottom = -74.0
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast_panel.visible = false
	_toast_panel.add_theme_stylebox_override("panel", _make_glass_stylebox(Color(0.92, 0.78, 0.46, 0.85)))
	_fx_layer.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.name = "PhotoToastLabel"
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.text = ""
	_toast_label.add_theme_font_size_override("font_size", 14)
	_toast_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.95, 1.0))
	_toast_panel.add_child(_toast_label)


func _make_glass_stylebox(border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.10, 0.86)
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0.0, 3.0)
	return sb


func _update_hud_readout() -> void:
	if _hud_fov_label != null and is_instance_valid(_hud_fov_label):
		_hud_fov_label.text = "FOV %d°" % roundi(_target_fov)


func _play_shutter_flash() -> void:
	if _shutter_flash == null or not is_instance_valid(_shutter_flash):
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
		_flash_tween = null

	_shutter_flash.visible = true
	_shutter_flash.color = Color(1.0, 0.99, 0.96, 0.0)
	if not is_inside_tree():
		_shutter_flash.visible = false
		return

	_flash_tween = create_tween()
	_flash_tween.tween_property(_shutter_flash, "color:a", 0.78, FLASH_IN_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_flash_tween.tween_property(_shutter_flash, "color:a", 0.0, FLASH_OUT_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_flash_tween.tween_callback(func() -> void:
		if _shutter_flash != null and is_instance_valid(_shutter_flash):
			_shutter_flash.visible = false
	)


func _show_toast(message: String, is_error: bool) -> void:
	_ensure_fx_ui()
	if _toast_panel == null or _toast_label == null:
		return

	_toast_label.text = message
	var border_col: Color = Color(0.90, 0.36, 0.34, 0.9) if is_error else Color(0.92, 0.78, 0.46, 0.85)
	_toast_panel.add_theme_stylebox_override("panel", _make_glass_stylebox(border_col))

	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
		_toast_tween = null

	_toast_panel.visible = true
	if not is_inside_tree():
		_toast_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
		return

	var hold_duration: float = maxf(0.2, TOAST_TOTAL_DURATION - TOAST_FADE_IN - TOAST_FADE_OUT)
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, TOAST_FADE_IN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_interval(hold_duration)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, TOAST_FADE_OUT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_toast_tween.tween_callback(func() -> void:
		if _toast_panel != null and is_instance_valid(_toast_panel):
			_toast_panel.visible = false
	)


# -----------------------------------------------------------------------------
# Safety Helpers
# -----------------------------------------------------------------------------
func _is_dialogue_blocking() -> bool:
	if _player != null and is_instance_valid(_player):
		if _player.has_method("get_is_dialogue_open"):
			return bool(_player.call("get_is_dialogue_open"))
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
