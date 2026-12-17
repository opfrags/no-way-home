class_name V5HarareTeleportMap
extends CanvasLayer
## =============================================================================
## No Way Home (V5) — Harare CBD Fast-Travel & Teleport Map UI (Q Overlay)
## -----------------------------------------------------------------------------
## Sleek dark-navy & gold interactive Harare CBD map overlay:
##   - Press Q to toggle open/closed (ESC also closes when open)
##   - Live player position dot with pulsing ring & heading indicator
##   - Clickable landmark pins with per-pin label offsets, dark pills & leader
##     lines (zero overlapping labels across all 18 CBD landmarks)
##   - Scrollable right-hand fast-travel list with 24px bottom margin so the
##     bottom entry is never clipped
## =============================================================================

signal teleport_requested(landmark_id: String, display_name: String, world_pos: Vector3, yaw_deg: float)
signal map_toggled(is_open: bool)

const COLOR_BG_DIM := Color(0.02, 0.04, 0.08, 0.72)
const COLOR_PANEL_NAVY := Color(0.05, 0.09, 0.16, 0.96)
const COLOR_PANEL_DEEP := Color(0.03, 0.06, 0.12, 0.98)
const COLOR_GOLD := Color(0.86, 0.71, 0.30, 1.0)
const COLOR_GOLD_DIM := Color(0.86, 0.71, 0.30, 0.45)
const COLOR_GOLD_BRIGHT := Color(1.0, 0.86, 0.44, 1.0)
const COLOR_TEXT_MAIN := Color(0.95, 0.96, 0.98, 1.0)
const COLOR_TEXT_MUTED := Color(0.64, 0.71, 0.82, 1.0)
const COLOR_PLAYER_DOT := Color(0.24, 0.92, 0.86, 1.0)
const COLOR_PILL_BG := Color(0.05, 0.09, 0.17, 0.92)
const COLOR_PILL_HOVER := Color(0.11, 0.17, 0.28, 0.96)

## World bounds mapped onto the interactive CBD canvas (meters)
const MAP_WORLD_MIN := Vector2(-690.0, -400.0)
const MAP_WORLD_MAX := Vector2(460.0, 360.0)

## All major Harare CBD landmarks with safe sidewalk teleport coordinates and
## tuned per-pin label offsets so no two pills overlap.
const CBD_TELEPORT_LANDMARKS: Array[Dictionary] = [
	{
		"id": "joina_city_tower",
		"name": "Joina City",
		"subtitle": "Jason Moyo Ave & Julius Nyerere Way",
		"category": "Retail & Tower",
		"world_pos": Vector3(-519.2, 0.0, 289.0),
		"teleport_pos": Vector3(-519.2, 0.25, 268.0),
		"yaw_deg": 180.0,
		"label_offset": Vector2(22.0, 12.0),
		"pin_color": Color(0.26, 0.76, 0.96),
	},
	{
		"id": "harare_main_post_office",
		"name": "Harare Main Post Office (ZimPost)",
		"subtitle": "Inez Terrace & Jason Moyo Ave",
		"category": "Civic Landmark",
		"world_pos": Vector3(-520.0, 0.0, 192.0),
		"teleport_pos": Vector3(-494.0, 0.25, 192.0),
		"yaw_deg": -90.0,
		"label_offset": Vector2(24.0, -14.0),
		"pin_color": Color(0.94, 0.64, 0.24),
	},
	{
		"id": "century_mall_harare",
		"name": "Century Mall / Century Towers",
		"subtitle": "Samora Machel Ave West",
		"category": "Commercial",
		"world_pos": Vector3(-611.28, 0.0, -177.49),
		"teleport_pos": Vector3(-584.0, 0.25, -177.49),
		"yaw_deg": -90.0,
		"label_offset": Vector2(-12.0, 28.0),
		"pin_color": Color(0.86, 0.71, 0.30),
	},
	{
		"id": "rbz_tower",
		"name": "Reserve Bank of Zimbabwe",
		"subtitle": "80 Samora Machel Ave",
		"category": "Financial HQ",
		"world_pos": Vector3(-290.46, 0.0, -339.34),
		"teleport_pos": Vector3(-290.46, 0.25, -315.0),
		"yaw_deg": 0.0,
		"label_offset": Vector2(22.0, -10.0),
		"pin_color": Color(0.96, 0.80, 0.32),
	},
	{
		"id": "anglican_cathedral_harare",
		"name": "Anglican Cathedral",
		"subtitle": "St Mary & All Saints, Nelson Mandela Ave",
		"category": "Heritage",
		"world_pos": Vector3(-101.65, 0.0, -118.79),
		"teleport_pos": Vector3(-101.65, 0.25, -94.0),
		"yaw_deg": 0.0,
		"label_offset": Vector2(-156.0, -28.0),
		"pin_color": Color(0.84, 0.68, 0.42),
	},
	{
		"id": "dominican_convent_harare",
		"name": "Dominican Convent",
		"subtitle": "Kwame Nkrumah Ave & Fourth St",
		"category": "Education & Heritage",
		"world_pos": Vector3(-35.0, 0.0, -184.0),
		"teleport_pos": Vector3(-35.0, 0.25, -155.0),
		"yaw_deg": 0.0,
		"label_offset": Vector2(26.0, -36.0),
		"pin_color": Color(0.92, 0.78, 0.48),
	},
	{
		"id": "africa_unity_square_fountain",
		"name": "Africa Unity Square",
		"subtitle": "Historic Central Park & Fountain",
		"category": "Civic Park",
		"world_pos": Vector3(31.79, 0.0, 33.17),
		"teleport_pos": Vector3(31.79, 0.25, 18.0),
		"yaw_deg": 180.0,
		"label_offset": Vector2(-62.0, 26.0),
		"pin_color": Color(0.32, 0.82, 0.52),
	},
	{
		"id": "parliament_zimbabwe",
		"name": "Parliament of Zimbabwe",
		"subtitle": "Nelson Mandela Ave & Third St",
		"category": "Government",
		"world_pos": Vector3(-2.03, 0.0, -129.24),
		"teleport_pos": Vector3(-2.03, 0.25, -108.0),
		"yaw_deg": 0.0,
		"label_offset": Vector2(32.0, -8.0),
		"pin_color": Color(0.88, 0.36, 0.36),
	},
	{
		"id": "meikles_hotel",
		"name": "Meikles Hotel",
		"subtitle": "Jason Moyo Ave (Africa Unity Sq)",
		"category": "Grand Hotel",
		"world_pos": Vector3(58.40, 0.0, 126.74),
		"teleport_pos": Vector3(58.40, 0.25, 106.0),
		"yaw_deg": 180.0,
		"label_offset": Vector2(24.0, 4.0),
		"pin_color": Color(0.94, 0.78, 0.38),
	},
	{
		"id": "eastgate_biomimetic_centre",
		"name": "Eastgate Centre",
		"subtitle": "Robert Mugabe Rd & Second St",
		"category": "Biomimetic Mall",
		"world_pos": Vector3(54.60, 0.0, 248.48),
		"teleport_pos": Vector3(54.60, 0.25, 270.0),
		"yaw_deg": 0.0,
		"label_offset": Vector2(24.0, 16.0),
		"pin_color": Color(0.90, 0.52, 0.30),
	},
	{
		"id": "karigamombe_centre",
		"name": "Karigamombe Centre",
		"subtitle": "Samora Machel Ave & Julius Nyerere",
		"category": "Tower & Arcade",
		"world_pos": Vector3(-457.87, 0.0, -201.13),
		"teleport_pos": Vector3(-457.87, 0.25, -218.0),
		"yaw_deg": 180.0,
		"label_offset": Vector2(22.0, -20.0),
		"pin_color": Color(0.86, 0.52, 0.34),
	},
	{
		"id": "herald_house",
		"name": "Herald House",
		"subtitle": "George Silundika Ave & Second St",
		"category": "Media HQ",
		"world_pos": Vector3(-144.84, 0.0, 71.59),
		"teleport_pos": Vector3(-144.84, 0.25, 96.0),
		"yaw_deg": 0.0,
		"label_offset": Vector2(-126.0, 18.0),
		"pin_color": Color(0.68, 0.78, 0.94),
	},
	{
		"id": "harvest_house",
		"name": "Harvest House",
		"subtitle": "Nelson Mandela Ave",
		"category": "Civic Building",
		"world_pos": Vector3(-235.0, 0.0, -55.0),
		"teleport_pos": Vector3(-235.0, 0.25, -30.0),
		"yaw_deg": 0.0,
		"label_offset": Vector2(-128.0, -24.0),
		"pin_color": Color(0.76, 0.70, 0.88),
	},
	{
		"id": "first_street_mall_canopy",
		"name": "First Street Mall",
		"subtitle": "Pedestrian Promenade",
		"category": "Promenade",
		"world_pos": Vector3(-307.32, 0.0, 22.11),
		"teleport_pos": Vector3(-307.32, 0.25, 4.0),
		"yaw_deg": 180.0,
		"label_offset": Vector2(-132.0, -18.0),
		"pin_color": Color(0.92, 0.62, 0.32),
	},
	{
		"id": "old_mutual_centre",
		"name": "Old Mutual Centre",
		"subtitle": "Third St & Jason Moyo Ave",
		"category": "Corporate Tower",
		"world_pos": Vector3(137.97, 0.0, 21.26),
		"teleport_pos": Vector3(114.0, 0.25, 21.26),
		"yaw_deg": 90.0,
		"label_offset": Vector2(22.0, -14.0),
		"pin_color": Color(0.26, 0.76, 0.54),
	},
	{
		"id": "zb_life_towers",
		"name": "ZB Life Towers",
		"subtitle": "Jason Moyo Ave & First St",
		"category": "Banking Tower",
		"world_pos": Vector3(-31.85, 0.0, 177.63),
		"teleport_pos": Vector3(-31.85, 0.25, 158.0),
		"yaw_deg": 180.0,
		"label_offset": Vector2(-136.0, 10.0),
		"pin_color": Color(0.28, 0.78, 0.46),
	},
	{
		"id": "fidelity_life_tower",
		"name": "Fidelity Life Tower",
		"subtitle": "Raleigh St & Julius Nyerere Way",
		"category": "High-Rise",
		"world_pos": Vector3(-594.69, 0.0, 10.82),
		"teleport_pos": Vector3(-566.0, 0.25, 10.82),
		"yaw_deg": -90.0,
		"label_offset": Vector2(-16.0, 24.0),
		"pin_color": Color(0.46, 0.72, 0.94),
	},
	{
		"id": "fourth_street_kombi_rank",
		"name": "Fourth Street Kombi Rank",
		"subtitle": "Simon Vengai Muzenda St",
		"category": "Transit Hub",
		"world_pos": Vector3(385.0, 0.0, -20.0),
		"teleport_pos": Vector3(358.0, 0.25, -20.0),
		"yaw_deg": 90.0,
		"label_offset": Vector2(-162.0, -26.0),
		"pin_color": Color(0.92, 0.74, 0.30),
	},
]

var _is_open: bool = false
var _player_ref: Node3D = null
var _teleport_callback: Callable = Callable()
var _prev_mouse_mode: int = Input.MOUSE_MODE_VISIBLE
var _hovered_id: String = ""
var _selected_id: String = "joina_city_tower"
var _pulse_time: float = 0.0

var _backdrop: ColorRect = null
var _main_panel: PanelContainer = null
var _map_canvas: _HarareMapCanvas = null
var _coords_label: Label = null
var _status_label: Label = null
var _scroll_container: ScrollContainer = null
var _list_vbox: VBoxContainer = null
var _list_buttons: Dictionary = {}


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	set_map_open(false)


func setup(player_node: Node3D = null, on_teleport: Callable = Callable()) -> void:
	_player_ref = player_node
	_teleport_callback = on_teleport


func set_player_node(player_node: Node3D) -> void:
	_player_ref = player_node


func is_map_open() -> bool:
	return _is_open


func toggle_map() -> void:
	set_map_open(not _is_open)


func open_map() -> void:
	set_map_open(true)


func close_map() -> void:
	set_map_open(false)


func set_map_open(open_state: bool) -> void:
	_is_open = open_state
	if is_instance_valid(_backdrop):
		_backdrop.visible = _is_open
	if is_instance_valid(_main_panel):
		_main_panel.visible = _is_open
	if DisplayServer.get_name() != "headless":
		if _is_open:
			_prev_mouse_mode = Input.get_mouse_mode()
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(_prev_mouse_mode)
	if _is_open and is_instance_valid(_map_canvas):
		_map_canvas.queue_redraw()
	map_toggled.emit(_is_open)


func get_landmarks() -> Array[Dictionary]:
	return CBD_TELEPORT_LANDMARKS


func _process(delta: float) -> void:
	if not _is_open:
		return
	_pulse_time += delta
	var ppos: Vector3 = _get_live_player_position()
	if is_instance_valid(_coords_label):
		_coords_label.text = "LIVE POSITION  X: %.1fm   Z: %.1fm" % [ppos.x, ppos.z]
	if is_instance_valid(_map_canvas):
		_map_canvas.player_world_pos = ppos
		_map_canvas.pulse_phase = _pulse_time
		_map_canvas.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kev: InputEventKey = event as InputEventKey
		if kev.keycode == KEY_Q:
			toggle_map()
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_ESCAPE and _is_open:
			close_map()
			get_viewport().set_input_as_handled()


func _get_live_player_position() -> Vector3:
	if is_instance_valid(_player_ref):
		return _player_ref.global_position
	if is_inside_tree():
		for grp: String in ["players", "player"]:
			var nodes: Array[Node] = get_tree().get_nodes_in_group(grp)
			for n: Node in nodes:
				if n is Node3D:
					_player_ref = n as Node3D
					return _player_ref.global_position
	return Vector3(-290.46, 0.0, -305.0)


func _trigger_teleport(lm: Dictionary) -> void:
	var lid: String = str(lm["id"])
	var lname: String = str(lm["name"])
	var tpos: Vector3 = lm.get("teleport_pos", lm["world_pos"]) as Vector3
	var yaw_deg: float = float(lm.get("yaw_deg", 0.0))
	_selected_id = lid
	_refresh_list_selection()

	if _teleport_callback.is_valid():
		_teleport_callback.call(lid, lname, tpos, yaw_deg)
	elif is_instance_valid(_player_ref):
		if _player_ref.has_method("teleport_to"):
			_player_ref.call("teleport_to", tpos, deg_to_rad(yaw_deg))
		else:
			_player_ref.global_position = tpos
			_player_ref.rotation_degrees.y = yaw_deg

	if is_instance_valid(_status_label):
		_status_label.text = "Fast-traveled to %s" % lname
	teleport_requested.emit(lid, lname, tpos, yaw_deg)
	close_map()


func _on_pin_hovered(lid: String) -> void:
	_hovered_id = lid
	if is_instance_valid(_map_canvas):
		_map_canvas.hovered_id = lid
		_map_canvas.queue_redraw()


func _on_pin_clicked(lm: Dictionary) -> void:
	_trigger_teleport(lm)


func _refresh_list_selection() -> void:
	for lid: String in _list_buttons.keys():
		var btn: Button = _list_buttons[lid] as Button
		if not is_instance_valid(btn):
			continue
		var is_sel: bool = (lid == _selected_id)
		btn.add_theme_color_override("font_color", COLOR_GOLD_BRIGHT if is_sel else COLOR_TEXT_MAIN)


# =============================================================================
# UI CONSTRUCTION (DARK-NAVY & GOLD THEME)
# =============================================================================

func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "MapBackdrop"
	_backdrop.color = COLOR_BG_DIM
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_main_panel = PanelContainer.new()
	_main_panel.name = "HarareMapPanel"
	_main_panel.anchor_left = 0.04
	_main_panel.anchor_top = 0.05
	_main_panel.anchor_right = 0.96
	_main_panel.anchor_bottom = 0.95
	_main_panel.offset_left = 0.0
	_main_panel.offset_top = 0.0
	_main_panel.offset_right = 0.0
	_main_panel.offset_bottom = 0.0

	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = COLOR_PANEL_NAVY
	panel_sb.border_color = COLOR_GOLD
	panel_sb.set_border_width_all(2)
	panel_sb.set_corner_radius_all(12)
	panel_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	panel_sb.shadow_size = 24
	_main_panel.add_theme_stylebox_override("panel", panel_sb)
	add_child(_main_panel)

	var outer_margin := MarginContainer.new()
	outer_margin.add_theme_constant_override("margin_left", 20)
	outer_margin.add_theme_constant_override("margin_right", 20)
	outer_margin.add_theme_constant_override("margin_top", 16)
	outer_margin.add_theme_constant_override("margin_bottom", 16)
	_main_panel.add_child(outer_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	outer_margin.add_child(root_vbox)

	# --- Header Bar ---
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_box)

	var title_lbl := Label.new()
	title_lbl.text = "HARARE CBD  •  FAST-TRAVEL MAP"
	title_lbl.add_theme_font_size_override("font_size", 22)
	title_lbl.add_theme_color_override("font_color", COLOR_GOLD_BRIGHT)
	title_box.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Click any landmark pin or list destination to teleport  |  [Q] Close  |  [T] Time of Day  |  [Tab] Camera"
	sub_lbl.add_theme_font_size_override("font_size", 12)
	sub_lbl.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	title_box.add_child(sub_lbl)

	_coords_label = Label.new()
	_coords_label.text = "LIVE POSITION  X: 0.0m   Z: 0.0m"
	_coords_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_coords_label.add_theme_font_size_override("font_size", 13)
	_coords_label.add_theme_color_override("font_color", COLOR_PLAYER_DOT)
	header.add_child(_coords_label)

	var close_btn := Button.new()
	close_btn.text = "  CLOSE [Q]  "
	close_btn.custom_minimum_size = Vector2(118, 36)
	close_btn.add_theme_font_size_override("font_size", 13)
	close_btn.add_theme_color_override("font_color", COLOR_GOLD_BRIGHT)
	var close_sb := StyleBoxFlat.new()
	close_sb.bg_color = COLOR_PANEL_DEEP
	close_sb.border_color = COLOR_GOLD
	close_sb.set_border_width_all(1)
	close_sb.set_corner_radius_all(6)
	close_btn.add_theme_stylebox_override("normal", close_sb)
	var close_hover := close_sb.duplicate() as StyleBoxFlat
	close_hover.bg_color = Color(0.16, 0.22, 0.34, 1.0)
	close_btn.add_theme_stylebox_override("hover", close_hover)
	close_btn.pressed.connect(close_map)
	header.add_child(close_btn)

	# Gold accent divider
	var sep := ColorRect.new()
	sep.color = COLOR_GOLD_DIM
	sep.custom_minimum_size = Vector2(0, 2)
	root_vbox.add_child(sep)

	# --- Body Split: Left Interactive Map Canvas + Right Scrollable Fast-Travel List ---
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 16)
	root_vbox.add_child(body_hbox)

	# Left Map Frame
	var map_frame := PanelContainer.new()
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_stretch_ratio = 2.45
	var map_sb := StyleBoxFlat.new()
	map_sb.bg_color = COLOR_PANEL_DEEP
	map_sb.border_color = COLOR_GOLD_DIM
	map_sb.set_border_width_all(1)
	map_sb.set_corner_radius_all(8)
	map_frame.add_theme_stylebox_override("panel", map_sb)
	body_hbox.add_child(map_frame)

	_map_canvas = _HarareMapCanvas.new()
	_map_canvas.name = "InteractiveMapCanvas"
	_map_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_canvas.landmarks = CBD_TELEPORT_LANDMARKS
	_map_canvas.world_min = MAP_WORLD_MIN
	_map_canvas.world_max = MAP_WORLD_MAX
	_map_canvas.pin_hovered.connect(_on_pin_hovered)
	_map_canvas.pin_clicked.connect(_on_pin_clicked)
	map_frame.add_child(_map_canvas)

	# Right Fast-Travel Sidebar
	var sidebar := PanelContainer.new()
	sidebar.custom_minimum_size = Vector2(310, 0)
	sidebar.size_flags_horizontal = Control.SIZE_FILL
	sidebar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side_sb := StyleBoxFlat.new()
	side_sb.bg_color = COLOR_PANEL_DEEP
	side_sb.border_color = COLOR_GOLD_DIM
	side_sb.set_border_width_all(1)
	side_sb.set_corner_radius_all(8)
	sidebar.add_theme_stylebox_override("panel", side_sb)
	body_hbox.add_child(sidebar)

	var side_margin := MarginContainer.new()
	side_margin.add_theme_constant_override("margin_left", 12)
	side_margin.add_theme_constant_override("margin_right", 12)
	side_margin.add_theme_constant_override("margin_top", 12)
	side_margin.add_theme_constant_override("margin_bottom", 24)
	sidebar.add_child(side_margin)

	var side_vbox := VBoxContainer.new()
	side_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_vbox.add_theme_constant_override("separation", 8)
	side_margin.add_child(side_vbox)

	var list_hdr := Label.new()
	list_hdr.text = "CBD LANDMARKS (%d)" % CBD_TELEPORT_LANDMARKS.size()
	list_hdr.add_theme_font_size_override("font_size", 14)
	list_hdr.add_theme_color_override("font_color", COLOR_GOLD)
	side_vbox.add_child(list_hdr)

	_scroll_container = ScrollContainer.new()
	_scroll_container.name = "LandmarkScrollContainer"
	_scroll_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_vbox.add_child(_scroll_container)

	var scroll_inner_margin := MarginContainer.new()
	scroll_inner_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_inner_margin.add_theme_constant_override("margin_right", 6)
	scroll_inner_margin.add_theme_constant_override("margin_bottom", 24)
	_scroll_container.add_child(scroll_inner_margin)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 6)
	scroll_inner_margin.add_child(_list_vbox)

	_list_buttons.clear()
	for lm: Dictionary in CBD_TELEPORT_LANDMARKS:
		var lid: String = str(lm["id"])
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 48)
		btn.text = "%s\n%s" % [str(lm["name"]), str(lm["subtitle"])]
		btn.add_theme_font_size_override("font_size", 12)
		btn.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
		btn.add_theme_color_override("font_hover_color", COLOR_GOLD_BRIGHT)

		var btn_sb := StyleBoxFlat.new()
		btn_sb.bg_color = Color(0.07, 0.12, 0.22, 0.92)
		btn_sb.border_color = Color(0.86, 0.71, 0.30, 0.28)
		btn_sb.set_border_width_all(1)
		btn_sb.set_corner_radius_all(6)
		btn_sb.content_margin_left = 10.0
		btn_sb.content_margin_right = 10.0
		btn_sb.content_margin_top = 6.0
		btn_sb.content_margin_bottom = 6.0
		btn.add_theme_stylebox_override("normal", btn_sb)

		var btn_hover := btn_sb.duplicate() as StyleBoxFlat
		btn_hover.bg_color = Color(0.13, 0.20, 0.34, 0.98)
		btn_hover.border_color = COLOR_GOLD
		btn.add_theme_stylebox_override("hover", btn_hover)

		var btn_pressed := btn_hover.duplicate() as StyleBoxFlat
		btn_pressed.bg_color = Color(0.18, 0.26, 0.40, 1.0)
		btn.add_theme_stylebox_override("pressed", btn_pressed)

		btn.mouse_entered.connect(_on_pin_hovered.bind(lid))
		btn.mouse_exited.connect(_on_pin_hovered.bind(""))
		btn.pressed.connect(_trigger_teleport.bind(lm))
		_list_vbox.add_child(btn)
		_list_buttons[lid] = btn

	# Bottom padding spacer inside VBox for guaranteed 24px bottom clearance
	var bottom_spacer := Control.new()
	bottom_spacer.custom_minimum_size = Vector2(0, 24)
	_list_vbox.add_child(bottom_spacer)

	_status_label = Label.new()
	_status_label.text = "Ready  •  Select any Harare CBD landmark"
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	side_vbox.add_child(_status_label)


# =============================================================================
# INNER INTERACTIVE MAP CANVAS (CUSTOM 2D VECTOR GRID + PINS + LEADER LINES)
# =============================================================================

class _HarareMapCanvas:
	extends Control

	signal pin_hovered(landmark_id: String)
	signal pin_clicked(landmark: Dictionary)

	var landmarks: Array[Dictionary] = []
	var world_min: Vector2 = Vector2(-690.0, -400.0)
	var world_max: Vector2 = Vector2(460.0, 360.0)
	var player_world_pos: Vector3 = Vector3.ZERO
	var hovered_id: String = ""
	var pulse_phase: float = 0.0

	var _pin_screen_cache: Array[Dictionary] = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func _world_to_canvas(wx: float, wz: float) -> Vector2:
		var pad := Vector2(48.0, 44.0)
		var usable := Vector2(maxf(size.x - pad.x * 2.0, 64.0), maxf(size.y - pad.y * 2.0, 64.0))
		var nx: float = clampf((wx - world_min.x) / maxf(world_max.x - world_min.x, 1.0), 0.0, 1.0)
		var nz: float = clampf((wz - world_min.y) / maxf(world_max.y - world_min.y, 1.0), 0.0, 1.0)
		return Vector2(pad.x + nx * usable.x, pad.y + nz * usable.y)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var mpos: Vector2 = (event as InputEventMouseMotion).position
			var hit: String = _find_hit_landmark_id(mpos)
			if hit != hovered_id:
				hovered_id = hit
				pin_hovered.emit(hit)
				queue_redraw()
		elif event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				var hit_id: String = _find_hit_landmark_id(mb.position)
				if hit_id != "":
					for lm: Dictionary in landmarks:
						if str(lm["id"]) == hit_id:
							pin_clicked.emit(lm)
							accept_event()
							return

	func _find_hit_landmark_id(mpos: Vector2) -> String:
		var best_id: String = ""
		var best_dist: float = 18.0
		for entry: Dictionary in _pin_screen_cache:
			var p: Vector2 = entry["pin"] as Vector2
			var pill_rect: Rect2 = entry["pill"] as Rect2
			if pill_rect.has_point(mpos):
				return str(entry["id"])
			var d: float = p.distance_to(mpos)
			if d < best_dist:
				best_dist = d
				best_id = str(entry["id"])
		return best_id

	func _draw() -> void:
		if size.x < 32.0 or size.y < 32.0:
			return
		var font: Font = ThemeDB.fallback_font
		var bg_rect := Rect2(Vector2.ZERO, size)
		draw_rect(bg_rect, Color(0.03, 0.06, 0.12, 1.0), true)

		# Subtle coordinate grid
		var grid_col := Color(0.14, 0.22, 0.34, 0.24)
		for gx in range(-600, 500, 100):
			var p0: Vector2 = _world_to_canvas(float(gx), world_min.y)
			var p1: Vector2 = _world_to_canvas(float(gx), world_max.y)
			draw_line(p0, p1, grid_col, 1.0)
		for gz in range(-300, 400, 100):
			var p0: Vector2 = _world_to_canvas(world_min.x, float(gz))
			var p1: Vector2 = _world_to_canvas(world_max.x, float(gz))
			draw_line(p0, p1, grid_col, 1.0)

		# Africa Unity Square park green footprint
		var aus_tl: Vector2 = _world_to_canvas(-28.0, -24.0)
		var aus_br: Vector2 = _world_to_canvas(92.0, 90.0)
		var aus_rect := Rect2(aus_tl, aus_br - aus_tl)
		draw_rect(aus_rect, Color(0.10, 0.30, 0.20, 0.42), true)
		draw_rect(aus_rect, Color(0.28, 0.68, 0.44, 0.55), false, 1.2)

		# Major Harare CBD avenues & streets
		var road_col := Color(0.32, 0.42, 0.56, 0.55)
		var major_ew: Array[Array] = [
			[-320.0, "Samora Machel Ave"],
			[-195.0, "Kwame Nkrumah Ave"],
			[-95.0, "Nelson Mandela Ave"],
			[125.0, "Jason Moyo Ave"],
			[265.0, "Robert Mugabe Rd"],
		]
		for r: Array in major_ew:
			var rz: float = float(r[0])
			var a: Vector2 = _world_to_canvas(-650.0, rz)
			var b: Vector2 = _world_to_canvas(430.0, rz)
			draw_line(a, b, road_col, 2.2)
			draw_string(font, Vector2(a.x + 6.0, a.y - 4.0), str(r[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.66, 0.80, 0.72))

		var major_ns: Array[Array] = [
			[-500.0, "Julius Nyerere Way"],
			[-307.0, "First St"],
			[-95.0, "Second St"],
			[105.0, "Third St"],
			[340.0, "Fourth St"],
		]
		for r: Array in major_ns:
			var rx: float = float(r[0])
			var a: Vector2 = _world_to_canvas(rx, -370.0)
			var b: Vector2 = _world_to_canvas(rx, 330.0)
			draw_line(a, b, road_col, 2.0)
			draw_string(font, Vector2(a.x + 4.0, a.y + 12.0), str(r[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.66, 0.80, 0.72))

		# Compass rose (top-right)
		var comp := Vector2(size.x - 36.0, 34.0)
		draw_circle(comp, 16.0, Color(0.06, 0.11, 0.20, 0.90))
		draw_arc(comp, 16.0, 0.0, TAU, 24, Color(0.86, 0.71, 0.30, 0.7), 1.4)
		draw_string(font, comp + Vector2(-4.0, 4.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.86, 0.44))

		# Draw all landmark pins, leader lines, and non-overlapping dark pills
		_pin_screen_cache.clear()
		var font_size: int = 11
		var placed_pills: Array[Rect2] = []

		for lm: Dictionary in landmarks:
			var lid: String = str(lm["id"])
			var lname: String = str(lm["name"])
			var wpos: Vector3 = lm["world_pos"] as Vector3
			var pcol: Color = lm.get("pin_color", Color(0.86, 0.71, 0.30)) as Color
			var loff: Vector2 = lm.get("label_offset", Vector2(18.0, -14.0)) as Vector2
			var pin_pt: Vector2 = _world_to_canvas(wpos.x, wpos.z)
			var is_hov: bool = (lid == hovered_id)

			var text_sz: Vector2 = font.get_string_size(lname, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			var pill_sz := Vector2(text_sz.x + 14.0, 20.0)
			var pill_pos: Vector2 = pin_pt + loff
			pill_pos.x = clampf(pill_pos.x, 8.0, size.x - pill_sz.x - 8.0)
			pill_pos.y = clampf(pill_pos.y, 8.0, size.y - pill_sz.y - 8.0)
			var pill_rect := Rect2(pill_pos, pill_sz)

			# Deterministic vertical nudge if any dynamic viewport aspect causes pill touch
			var safety: int = 0
			while safety < 6:
				var collided: bool = false
				for prev_r: Rect2 in placed_pills:
					if pill_rect.grow(2.0).intersects(prev_r):
						collided = true
						if pill_rect.position.y >= prev_r.position.y:
							pill_rect.position.y = prev_r.end.y + 4.0
						else:
							pill_rect.position.y = prev_r.position.y - pill_rect.size.y - 4.0
						pill_rect.position.y = clampf(pill_rect.position.y, 8.0, size.y - pill_sz.y - 8.0)
						break
				if not collided:
					break
				safety += 1
			placed_pills.append(pill_rect)

			# Leader line from pin to nearest pill edge
			var pill_anchor := Vector2(
				clampf(pin_pt.x, pill_rect.position.x, pill_rect.end.x),
				clampf(pin_pt.y, pill_rect.position.y, pill_rect.end.y)
			)
			var line_col := Color(1.0, 0.86, 0.44, 0.92) if is_hov else Color(0.86, 0.71, 0.30, 0.55)
			draw_line(pin_pt, pill_anchor, line_col, 1.6 if is_hov else 1.1)

			# Pin dot & outer ring
			var dot_r: float = 6.5 if is_hov else 4.8
			draw_circle(pin_pt, dot_r + 2.0, Color(0.02, 0.04, 0.08, 0.95))
			draw_circle(pin_pt, dot_r, pcol)
			if is_hov:
				draw_arc(pin_pt, dot_r + 5.0, 0.0, TAU, 24, Color(1.0, 0.86, 0.44, 0.95), 2.0)

			# Dark pill & gold border + label
			draw_rect(pill_rect, Color(0.11, 0.17, 0.28, 0.96) if is_hov else Color(0.05, 0.09, 0.17, 0.92), true)
			draw_rect(pill_rect, Color(1.0, 0.86, 0.44, 1.0) if is_hov else Color(0.86, 0.71, 0.30, 0.55), false, 1.5 if is_hov else 1.0)
			draw_string(
				font,
				Vector2(pill_rect.position.x + 7.0, pill_rect.position.y + 14.0),
				lname,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				font_size,
				Color(1.0, 0.92, 0.62) if is_hov else Color(0.95, 0.96, 0.98)
			)

			_pin_screen_cache.append({
				"id": lid,
				"pin": pin_pt,
				"pill": pill_rect,
			})

		# Live Player Position Dot with pulsing ring
		var pl_pt: Vector2 = _world_to_canvas(player_world_pos.x, player_world_pos.z)
		var pulse_r: float = 10.0 + sin(pulse_phase * 4.0) * 3.5
		draw_arc(pl_pt, pulse_r, 0.0, TAU, 28, Color(0.24, 0.92, 0.86, 0.78), 2.0)
		draw_circle(pl_pt, 6.2, Color(0.02, 0.05, 0.10, 1.0))
		draw_circle(pl_pt, 4.6, Color(0.24, 0.92, 0.86, 1.0))
		var you_rect := Rect2(pl_pt + Vector2(10.0, -10.0), Vector2(36.0, 17.0))
		draw_rect(you_rect, Color(0.04, 0.22, 0.24, 0.94), true)
		draw_rect(you_rect, Color(0.24, 0.92, 0.86, 0.90), false, 1.0)
		draw_string(font, you_rect.position + Vector2(6.0, 12.0), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.90, 1.0, 0.98))
