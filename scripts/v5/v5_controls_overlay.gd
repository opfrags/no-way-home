class_name V5ControlsOverlay
extends CanvasLayer
## =============================================================================
## No Way Home (V10) — Harare Controls & Feature Guide HUD Overlay ([F1])
## -----------------------------------------------------------------------------
## Sleek, non-intrusive toggleable controls & V10 feature reference overlay:
##   - Starts collapsed with a tiny translucent bottom-right "[F1] Controls" pill
##     so it never clutters Harare gameplay or overlaps the minimap, mission
##     tracker, or citizen counter.
##   - Pressing [F1] toggles a dark-glass & warm-gold modal listing every
##     playable V10 control across Movement & Combat, Harare Citizens & Story,
##     Character & Style, and World, Camera & Audio.
##   - Pressing [Esc] or clicking the backdrop/close button dismisses the modal.
## =============================================================================

signal overlay_toggled(is_open: bool)

const HUD_LAYER_INDEX: int = 85

## Dark-glass & Harare Highveld gold palette (matched to V5/V10 HUD suite)
const COLOR_SCRIM := Color(0.02, 0.04, 0.08, 0.72)
const COLOR_GLASS_PANEL := Color(0.05, 0.08, 0.14, 0.94)
const COLOR_GLASS_SECTION := Color(0.07, 0.11, 0.19, 0.82)
const COLOR_HINT_BG := Color(0.05, 0.08, 0.14, 0.56)
const COLOR_HINT_HOVER := Color(0.09, 0.14, 0.23, 0.84)
const COLOR_KEYCAP_BG := Color(0.11, 0.16, 0.27, 0.96)
const COLOR_GOLD := Color(0.86, 0.71, 0.30, 1.0)
const COLOR_GOLD_BRIGHT := Color(1.0, 0.88, 0.48, 1.0)
const COLOR_GOLD_BORDER := Color(0.86, 0.71, 0.30, 0.45)
const COLOR_GOLD_SUBTLE := Color(0.86, 0.71, 0.30, 0.24)
const COLOR_TEXT_MAIN := Color(0.95, 0.96, 0.98, 1.0)
const COLOR_TEXT_MUTED := Color(0.68, 0.74, 0.84, 1.0)
const COLOR_ACCENT_TEAL := Color(0.28, 0.88, 0.82, 1.0)
const COLOR_CLOSE_BG := Color(0.12, 0.16, 0.25, 0.90)
const COLOR_CLOSE_HOVER := Color(0.24, 0.20, 0.14, 0.96)

const CONTROL_GROUPS: Array[Dictionary] = [
	{
		"title": "MOVEMENT & COMBAT",
		"accent": Color(0.28, 0.88, 0.82, 1.0),
		"entries": [
			{"keys": "WASD", "action": "Move", "detail": "Explore Harare CBD streets & interiors"},
			{"keys": "Shift", "action": "Sprint", "detail": "Fast dash across avenues & plazas"},
			{"keys": "Space", "action": "Jump", "detail": "Vault curbs & urban obstacles"},
			{"keys": "Left Click", "action": "Punch Combo", "detail": "Chain close-quarters melee strikes"},
		],
	},
	{
		"title": "HARARE CITIZENS & STORY",
		"accent": Color(0.96, 0.78, 0.34, 1.0),
		"entries": [
			{"keys": "E", "action": "Talk to Citizens / Story NPCs", "detail": "Speak with any of 512 Harare Citizens (Aria Blake, Jacket Man)"},
			{"keys": "F", "action": "Econet Tech Shop", "detail": "Browse Joina City Econet Tech Shop, Harare Roast Coffee Bar & Street Kiosks"},
			{"keys": "V", "action": "Play Mission 1 Cutscene", "detail": "Play the Harare CBD Mission 1 intro cutscene"},
			{"keys": "N", "action": "Harare Story Directory", "detail": "Open the 512-Citizen Harare Story Directory"},
			{"keys": "J", "action": "Cycle Story Mission", "detail": "Cycle the active Harare Story Mission"},
		],
	},
	{
		"title": "CHARACTER & STYLE",
		"accent": Color(0.88, 0.56, 0.92, 1.0),
		"entries": [
			{"keys": "C", "action": "Swap Playable Character", "detail": "Switch between Streetwear Protagonist & Freya"},
			{"keys": "O", "action": "Cycle Streetwear Outfits", "detail": "Cycle through 6 Pinterest Streetwear Outfits"},
			{"keys": "1–4", "action": "Character Emotes", "detail": "Greet (1), Chill (2), Phone (3), Ready (4)"},
		],
	},
	{
		"title": "WORLD, CAMERA & AUDIO",
		"accent": Color(0.46, 0.76, 0.98, 1.0),
		"entries": [
			{"keys": "T", "action": "Harare Day-Night Time", "detail": "Cycle time of day (Shift+T for Live Cycle)"},
			{"keys": "G", "action": "Highveld Weather", "detail": "Cycle Harare Highveld weather conditions"},
			{"keys": "P", "action": "Free-Cam Photo Mode", "detail": "Detached cinematic camera & photo tools"},
			{"keys": "M", "action": "Mute Ambience", "detail": "Toggle Harare CBD ambient soundscape"},
			{"keys": "Tab", "action": "Harare Teleport Map", "detail": "Open fast-travel map across CBD landmarks"},
		],
	},
]

var _is_open: bool = false
var _hint_enabled: bool = true
var _prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _player_ref: Node3D = null
var _fade_tween: Tween = null

var _root: Control = null
var _hint_button: Button = null
var _scrim: ColorRect = null
var _modal_center: CenterContainer = null
var _modal_panel: PanelContainer = null
var _close_button: Button = null


func _ready() -> void:
	layer = HUD_LAYER_INDEX
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	set_overlay_open(false)


func setup(p_player: Node3D = null) -> void:
	_player_ref = p_player


func is_overlay_open() -> bool:
	return _is_open


func is_open() -> bool:
	return _is_open


func get_control_groups() -> Array[Dictionary]:
	return CONTROL_GROUPS


func toggle_overlay() -> void:
	set_overlay_open(not _is_open)


func open_overlay() -> void:
	set_overlay_open(true)


func close_overlay() -> void:
	set_overlay_open(false)


func set_hint_visible(visible_state: bool) -> void:
	_hint_enabled = visible_state
	if is_instance_valid(_hint_button):
		_hint_button.visible = _hint_enabled and not _is_open


func set_overlay_open(open_state: bool) -> void:
	var was_open: bool = _is_open
	_is_open = open_state

	if _fade_tween != null and is_instance_valid(_fade_tween):
		_fade_tween.kill()
		_fade_tween = null

	if is_instance_valid(_hint_button):
		_hint_button.visible = _hint_enabled and not _is_open

	var is_headless: bool = DisplayServer.get_name() == "headless"

	if _is_open:
		if is_instance_valid(_scrim):
			_scrim.visible = true
		if is_instance_valid(_modal_center):
			_modal_center.visible = true
		if not is_headless and is_instance_valid(_scrim) and is_instance_valid(_modal_panel):
			_scrim.modulate.a = 0.0
			_modal_panel.modulate.a = 0.0
			_fade_tween = create_tween()
			_fade_tween.set_parallel(true)
			_fade_tween.tween_property(_scrim, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_fade_tween.tween_property(_modal_panel, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			if is_instance_valid(_scrim):
				_scrim.modulate.a = 1.0
			if is_instance_valid(_modal_panel):
				_modal_panel.modulate.a = 1.0
	else:
		if is_instance_valid(_scrim):
			_scrim.visible = false
			_scrim.modulate.a = 1.0
		if is_instance_valid(_modal_center):
			_modal_center.visible = false
		if is_instance_valid(_modal_panel):
			_modal_panel.modulate.a = 1.0

	if not is_headless and was_open != _is_open:
		if _is_open:
			_prev_mouse_mode = Input.get_mouse_mode()
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(_prev_mouse_mode)

	if was_open != _is_open:
		overlay_toggled.emit(_is_open)


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_F1:
				toggle_overlay()
				var vp: Viewport = get_viewport()
				if vp != null:
					vp.set_input_as_handled()
			elif kev.keycode == KEY_ESCAPE and _is_open:
				close_overlay()
				var vp: Viewport = get_viewport()
				if vp != null:
					vp.set_input_as_handled()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "V5ControlsOverlayRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_corner_hint()
	_build_modal()


func _build_corner_hint() -> void:
	_hint_button = Button.new()
	_hint_button.name = "ControlsCornerHint"
	_hint_button.text = "[F1] Controls"
	_hint_button.focus_mode = Control.FOCUS_NONE
	_hint_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_hint_button.anchor_left = 1.0
	_hint_button.anchor_right = 1.0
	_hint_button.anchor_top = 1.0
	_hint_button.anchor_bottom = 1.0
	_hint_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_button.offset_right = -18.0
	_hint_button.offset_bottom = -16.0
	_hint_button.offset_left = -132.0
	_hint_button.offset_top = -44.0

	_hint_button.add_theme_font_size_override("font_size", 12)
	_hint_button.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98, 0.88))
	_hint_button.add_theme_color_override("font_hover_color", COLOR_GOLD_BRIGHT)
	_hint_button.add_theme_color_override("font_pressed_color", COLOR_GOLD)

	var style_normal: StyleBoxFlat = _make_box(COLOR_HINT_BG, COLOR_GOLD_SUBTLE, 1, 14, 12, 5)
	var style_hover: StyleBoxFlat = _make_box(COLOR_HINT_HOVER, COLOR_GOLD_BORDER, 1, 14, 12, 5)
	_hint_button.add_theme_stylebox_override("normal", style_normal)
	_hint_button.add_theme_stylebox_override("hover", style_hover)
	_hint_button.add_theme_stylebox_override("pressed", style_hover)
	_hint_button.pressed.connect(open_overlay)

	_root.add_child(_hint_button)


func _build_modal() -> void:
	_scrim = ColorRect.new()
	_scrim.name = "ControlsScrim"
	_scrim.color = COLOR_SCRIM
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.gui_input.connect(_on_scrim_gui_input)
	_root.add_child(_scrim)

	_modal_center = CenterContainer.new()
	_modal_center.name = "ControlsModalCenter"
	_modal_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_modal_center)

	_modal_panel = PanelContainer.new()
	_modal_panel.name = "ControlsModalPanel"
	_modal_panel.custom_minimum_size = Vector2(880.0, 610.0)
	_modal_panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var panel_style: StyleBoxFlat = _make_box(COLOR_GLASS_PANEL, COLOR_GOLD_BORDER, 1, 16, 24, 20)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
	panel_style.shadow_size = 24
	panel_style.shadow_offset = Vector2(0.0, 10.0)
	_modal_panel.add_theme_stylebox_override("panel", panel_style)
	_modal_center.add_child(_modal_panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 14)
	_modal_panel.add_child(main_vbox)

	main_vbox.add_child(_build_header())
	main_vbox.add_child(_build_gold_divider())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(grid)

	for group: Dictionary in CONTROL_GROUPS:
		grid.add_child(_build_group_card(group))

	main_vbox.add_child(_build_gold_divider())
	main_vbox.add_child(_build_footer())


func _build_header() -> HBoxContainer:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	header.add_child(title_box)

	var eyebrow := Label.new()
	eyebrow.text = "NO WAY HOME  •  HARARE, ZIMBABWE  •  V10 FEATURE GUIDE"
	eyebrow.add_theme_font_size_override("font_size", 11)
	eyebrow.add_theme_color_override("font_color", COLOR_GOLD)
	title_box.add_child(eyebrow)

	var title := Label.new()
	title.text = "Harare Controls & Playable Features"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	title_box.add_child(title)

	_close_button = Button.new()
	_close_button.name = "CloseControlsButton"
	_close_button.text = "Close  [F1 / Esc]"
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.add_theme_font_size_override("font_size", 12)
	_close_button.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	_close_button.add_theme_color_override("font_hover_color", COLOR_GOLD_BRIGHT)
	var close_normal: StyleBoxFlat = _make_box(COLOR_CLOSE_BG, COLOR_GOLD_SUBTLE, 1, 10, 12, 6)
	var close_hover: StyleBoxFlat = _make_box(COLOR_CLOSE_HOVER, COLOR_GOLD, 1, 10, 12, 6)
	_close_button.add_theme_stylebox_override("normal", close_normal)
	_close_button.add_theme_stylebox_override("hover", close_hover)
	_close_button.add_theme_stylebox_override("pressed", close_hover)
	_close_button.pressed.connect(close_overlay)
	header.add_child(_close_button)

	return header


func _build_group_card(group: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		_make_box(COLOR_GLASS_SECTION, COLOR_GOLD_SUBTLE, 1, 12, 14, 12)
	)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	card.add_child(vbox)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	vbox.add_child(header_row)

	var accent_color: Color = group.get("accent", COLOR_GOLD) as Color
	var dot := PanelContainer.new()
	dot.custom_minimum_size = Vector2(8.0, 8.0)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", _make_box(accent_color, accent_color, 0, 4, 0, 0))
	header_row.add_child(dot)

	var group_title := Label.new()
	group_title.text = str(group.get("title", "CONTROLS"))
	group_title.add_theme_font_size_override("font_size", 12)
	group_title.add_theme_color_override("font_color", accent_color)
	header_row.add_child(group_title)

	var entries: Array = group.get("entries", []) as Array
	for item_var: Variant in entries:
		if item_var is Dictionary:
			vbox.add_child(_build_control_row(item_var as Dictionary))

	return card


func _build_control_row(entry: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)

	var key_badge := PanelContainer.new()
	key_badge.custom_minimum_size = Vector2(82.0, 26.0)
	key_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key_badge.add_theme_stylebox_override(
		"panel",
		_make_box(COLOR_KEYCAP_BG, COLOR_GOLD_BORDER, 1, 7, 8, 3)
	)
	row.add_child(key_badge)

	var key_label := Label.new()
	key_label.text = str(entry.get("keys", ""))
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key_label.add_theme_font_size_override("font_size", 12)
	key_label.add_theme_color_override("font_color", COLOR_GOLD_BRIGHT)
	key_badge.add_child(key_label)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 1)
	row.add_child(text_col)

	var action_label := Label.new()
	action_label.text = str(entry.get("action", ""))
	action_label.add_theme_font_size_override("font_size", 13)
	action_label.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	text_col.add_child(action_label)

	var detail_text: String = str(entry.get("detail", ""))
	if not detail_text.is_empty():
		var detail_label := Label.new()
		detail_label.text = detail_text
		detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail_label.add_theme_font_size_override("font_size", 11)
		detail_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
		text_col.add_child(detail_label)

	return row


func _build_footer() -> HBoxContainer:
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)

	var left_hint := Label.new()
	left_hint.text = "Tip: Press [F1] anytime during gameplay to show or hide this reference."
	left_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_hint.add_theme_font_size_override("font_size", 11)
	left_hint.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	footer.add_child(left_hint)

	var right_badge := Label.new()
	right_badge.text = "Harare CBD • 512 Citizens Live"
	right_badge.add_theme_font_size_override("font_size", 11)
	right_badge.add_theme_color_override("font_color", COLOR_ACCENT_TEAL)
	footer.add_child(right_badge)

	return footer


func _build_gold_divider() -> ColorRect:
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0.0, 1.0)
	line.color = COLOR_GOLD_SUBTLE
	return line


func _make_box(
	bg_color: Color,
	border_color: Color,
	border_w: int,
	radius: int,
	pad_x: int,
	pad_y: int
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	return sb


func _on_scrim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _is_open:
			close_overlay()
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()
