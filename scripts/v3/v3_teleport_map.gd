extends CanvasLayer
## =============================================================================
## No Way Home (V3) — Interactive Harare City Teleport Map Overlay (Phase 2)
## -----------------------------------------------------------------------------
## Full-screen fast-travel & cartographic overlay for Harare, Zimbabwe.
##
## Controls:
##   - Press Q            : Open the Harare Teleport Map (MOUSE_MODE_VISIBLE).
##   - Press Esc or Q     : Close the map immediately (MOUSE_MODE_CAPTURED).
##   - Click pin / list   : Select landmark, inspect details & live distance (m).
##   - Double-click / Ent : Teleport immediately to selected landmark & close.
##   - Mouse Wheel        : Zoom in/out around cursor (0.75x .. 5.5x).
##   - Drag (LMB / RMB)   : Pan the city map.
##
## Signals:
##   - map_opened()
##   - map_closed()
##   - landmark_selected(landmark_dict: Dictionary)
##   - teleport_requested(landmark_dict: Dictionary)
##
## World Coordinate Contract (HarareGeo):
##   1 unit = 1 metre | +X = east | -Z = north | +Y = up
##   Origin (0, 0, 0) = Samora Machel Ave x Julius Nyerere Way (-17.8292, 31.0522)
## =============================================================================

class_name V3TeleportMap

signal map_opened
signal map_closed
signal landmark_selected(landmark_dict: Dictionary)
signal teleport_requested(landmark_dict: Dictionary)

@export var registry_path: String = ""
@export var start_open: bool = false
@export var restore_mouse_mode_on_close: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

const DISTRICT_REGIONS: Array[String] = [
	"All",
	"CBD",
	"North",
	"West",
	"South/Mbare",
	"East",
]

const CATEGORY_COLORS: Dictionary = {
	"district": Color(0.96, 0.72, 0.25, 1.0),   # Warm Harare gold
	"landmark": Color(0.99, 0.85, 0.35, 1.0),   # Bright sunlit gold
	"shopping": Color(0.39, 0.82, 0.72, 1.0),   # Emerald-teal
	"transport": Color(0.92, 0.45, 0.36, 1.0),  # Terracotta / kombi & rail red
	"civic": Color(0.55, 0.72, 0.98, 1.0),      # Sky blue
	"sports": Color(0.58, 0.86, 0.46, 1.0),     # Turf green
	"culture": Color(0.84, 0.56, 0.92, 1.0),    # Jacaranda violet
	"industrial": Color(0.82, 0.62, 0.44, 1.0), # Ochre
	"education": Color(0.48, 0.80, 0.94, 1.0),  # Cyan
	"medical": Color(0.96, 0.42, 0.52, 1.0),    # Coral red
}

const FILTER_CATEGORIES: Array[Dictionary] = [
	{"id": "all", "label": "All"},
	{"id": "landmark", "label": "Landmarks"},
	{"id": "district", "label": "Districts"},
	{"id": "shopping", "label": "Shopping"},
	{"id": "transport", "label": "Transport"},
	{"id": "civic", "label": "Civic"},
	{"id": "sports", "label": "Sports"},
	{"id": "culture", "label": "Culture"},
]

var _is_open: bool = false
var _registry: Dictionary = {}
var _landmarks: Array[Dictionary] = []
var _filtered_landmarks: Array[Dictionary] = []
var _district_zones: Array[Dictionary] = []
var _arterial_roads: Array[Dictionary] = []
var _rail_lines: Array[Dictionary] = []
var _world_bounds: Dictionary = {
	"min_x": -14800.0,
	"max_x": 17200.0,
	"min_z": -13200.0,
	"max_z": 12800.0,
}

var _selected_landmark: Dictionary = {}
var _active_region: String = "All"
var _active_category: String = "all"
var _active_district: String = "All Districts"
var _search_query: String = ""

var _player_node: Node3D = null
var _player_world_pos: Vector3 = Vector3.ZERO
var _last_distance_refresh_pos: Vector3 = Vector3(INF, INF, INF)
var _player_yaw_deg: float = 0.0

# UI references
var _overlay_root: Control = null
var _player_status_label: Label = null
var _map_canvas: HarareMapCanvas = null
var _search_input: LineEdit = null
var _district_filter: OptionButton = null
var _region_buttons: Dictionary = {}
var _category_buttons: Dictionary = {}
var _landmark_list: ItemList = null
var _count_label: Label = null

# Info card references
var _info_card: PanelContainer = null
var _info_title: Label = null
var _info_meta: Label = null
var _info_desc: Label = null
var _info_coords: Label = null
var _teleport_button: Button = null


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_registry_auto()
	_bind_or_build_ui()
	_populate_district_dropdown()
	_apply_filters()
	if not _landmarks.is_empty():
		_select_landmark(_landmarks[0], false)

	if start_open:
		open_map()
	else:
		_set_overlay_visible(false)


func _process(delta: float) -> void:
	if not _is_open:
		return

	if _player_node != null and is_instance_valid(_player_node):
		_player_world_pos = _player_node.global_position
		_player_yaw_deg = rad_to_deg(_player_node.global_rotation.y)
		_update_player_status_label()
		if _player_world_pos.distance_squared_to(_last_distance_refresh_pos) > 25.0:
			_last_distance_refresh_pos = _player_world_pos
			_refresh_live_distances()

	if _map_canvas != null:
		_map_canvas.player_world_pos = _player_world_pos
		_map_canvas.player_yaw_deg = _player_yaw_deg
		_map_canvas.advance_animation(delta)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if key_event.keycode == KEY_ESCAPE:
		if _is_open:
			if _search_input != null and _search_input.has_focus():
				_search_input.release_focus()
			close_map()
			get_viewport().set_input_as_handled()
		return

	if key_event.keycode == KEY_Q:
		if not _is_open:
			open_map()
			get_viewport().set_input_as_handled()
		elif _search_input == null or not _search_input.has_focus():
			close_map()
			get_viewport().set_input_as_handled()
		return

	if _is_open and (key_event.keycode == KEY_ENTER or key_event.keycode == KEY_KP_ENTER):
		if _selected_landmark.is_empty() and not _filtered_landmarks.is_empty():
			_select_landmark(_filtered_landmarks[0], false)
		if not _selected_landmark.is_empty():
			teleport_to_selected()
			get_viewport().set_input_as_handled()


# =============================================================================
# Public API
# =============================================================================

func open_map() -> void:
	if _is_open:
		return
	_is_open = true
	_set_overlay_visible(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_update_player_status_label()
	_refresh_live_distances()
	if _map_canvas != null:
		_map_canvas.queue_redraw()
	map_opened.emit()


func close_map() -> void:
	if not _is_open:
		return
	_is_open = false
	_set_overlay_visible(false)
	Input.set_mouse_mode(restore_mouse_mode_on_close)
	map_closed.emit()


func toggle_map() -> void:
	if _is_open:
		close_map()
	else:
		open_map()


func is_map_open() -> bool:
	return _is_open


func set_player_node(node: Node3D) -> void:
	_player_node = node
	if _player_node != null and is_instance_valid(_player_node):
		set_player_world_position(_player_node.global_position, rad_to_deg(_player_node.global_rotation.y))


func set_player_world_position(pos: Vector3, yaw_deg: float = 0.0) -> void:
	_player_world_pos = pos
	_player_yaw_deg = yaw_deg
	_last_distance_refresh_pos = pos
	if _map_canvas != null:
		_map_canvas.player_world_pos = pos
		_map_canvas.player_yaw_deg = yaw_deg
		_map_canvas.queue_redraw()
	_update_player_status_label()
	_refresh_live_distances()


func set_region_filter(region_name: String) -> void:
	if region_name in DISTRICT_REGIONS:
		_on_region_clicked(region_name)


func get_all_landmarks() -> Array[Dictionary]:
	return _landmarks.duplicate(true)


func select_landmark_by_id(landmark_id: String) -> bool:
	for lm: Dictionary in _landmarks:
		if str(lm.get("id", "")) == landmark_id:
			_select_landmark(lm, true)
			return true
	return false


func teleport_to_selected() -> void:
	if _selected_landmark.is_empty():
		return
	var payload: Dictionary = _selected_landmark.duplicate(true)
	var safe_pos: Vector3 = _landmark_spawn_pos(payload)
	payload["world_vector3"] = safe_pos
	payload["safe_spawn_pos"] = [safe_pos.x, safe_pos.y, safe_pos.z]
	close_map()
	teleport_requested.emit(payload)


func load_registry(path: String) -> bool:
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	var raw: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_error("V3TeleportMap: Invalid JSON registry at %s" % path)
		return false

	_registry = parsed as Dictionary
	var wb: Variant = _registry.get("world_bounds", {})
	if wb is Dictionary and not (wb as Dictionary).is_empty():
		_world_bounds = wb as Dictionary

	_landmarks.clear()
	for entry: Variant in _registry.get("landmarks", []):
		if entry is Dictionary:
			_landmarks.append(entry as Dictionary)

	_district_zones.clear()
	for zone: Variant in _registry.get("district_zones", []):
		if zone is Dictionary:
			_district_zones.append(zone as Dictionary)

	_arterial_roads.clear()
	for road: Variant in _registry.get("arterial_roads", []):
		if road is Dictionary:
			_arterial_roads.append(road as Dictionary)

	_rail_lines.clear()
	for rail: Variant in _registry.get("rail_lines", []):
		if rail is Dictionary:
			_rail_lines.append(rail as Dictionary)

	if _map_canvas != null:
		_map_canvas.configure(
			_world_bounds,
			_district_zones,
			_arterial_roads,
			_rail_lines,
			_landmarks,
			CATEGORY_COLORS
		)
	return not _landmarks.is_empty()


# =============================================================================
# Registry Auto-Discovery
# =============================================================================

func _load_registry_auto() -> void:
	var candidates: Array[String] = []
	if not registry_path.is_empty():
		candidates.append(registry_path)

	var script_res: Resource = get_script()
	if script_res != null and not script_res.resource_path.is_empty():
		candidates.append(script_res.resource_path.get_base_dir().path_join("harare_landmarks_registry.json"))

	candidates.append("res://v3_agents/04_teleport_map_ui/harare_landmarks_registry.json")
	candidates.append("res://data/harare_landmarks_registry.json")
	candidates.append("res://scenes/ui/harare_landmarks_registry.json")

	for p: String in candidates:
		if load_registry(p):
			return

	push_warning("V3TeleportMap: Could not locate harare_landmarks_registry.json; using minimal CBD fallback.")
	_landmarks = [
		{
			"id": "cbd_origin",
			"name": "Central Harare CBD",
			"district": "Central Harare CBD",
			"region": "CBD",
			"category": "district",
			"description": "Samora Machel Ave x Julius Nyerere Way (Origin 0,0).",
			"world_pos": [0.0, 0.5, 0.0],
			"spawn_offset": [0.0, 0.5, 6.0],
			"spawn_pos": [0.0, 0.5, 6.0],
			"map_uv": [0.4625, 0.5077],
			"yaw_deg": 0.0,
		}
	]


# =============================================================================
# UI Binding & Construction
# =============================================================================

func _bind_or_build_ui() -> void:
	_overlay_root = get_node_or_null("OverlayRoot") as Control
	if _overlay_root == null:
		_overlay_root = _build_default_ui_tree()
		add_child(_overlay_root)

	_player_status_label = _overlay_root.find_child("PlayerStatusLabel", true, false) as Label
	_search_input = _overlay_root.find_child("SearchInput", true, false) as LineEdit
	_district_filter = _overlay_root.find_child("DistrictFilter", true, false) as OptionButton
	_landmark_list = _overlay_root.find_child("LandmarkList", true, false) as ItemList
	_count_label = _overlay_root.find_child("CountLabel", true, false) as Label

	_info_card = _overlay_root.find_child("InfoCard", true, false) as PanelContainer
	_info_title = _overlay_root.find_child("InfoTitle", true, false) as Label
	_info_meta = _overlay_root.find_child("InfoMeta", true, false) as Label
	_info_desc = _overlay_root.find_child("InfoDesc", true, false) as Label
	_info_coords = _overlay_root.find_child("InfoCoords", true, false) as Label
	_teleport_button = _overlay_root.find_child("TeleportButton", true, false) as Button

	# Mount custom interactive map canvas inside MapCanvasHost
	var host: Control = _overlay_root.find_child("MapCanvasHost", true, false) as Control
	if host != null:
		_map_canvas = HarareMapCanvas.new()
		_map_canvas.name = "HarareMapCanvas"
		_map_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_map_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
		host.add_child(_map_canvas)
		host.move_child(_map_canvas, 0)
		_map_canvas.configure(
			_world_bounds,
			_district_zones,
			_arterial_roads,
			_rail_lines,
			_landmarks,
			CATEGORY_COLORS
		)
		_map_canvas.pin_clicked.connect(_on_canvas_pin_clicked)
		_map_canvas.pin_double_clicked.connect(_on_canvas_pin_double_clicked)

	# Wire header buttons
	var close_btn: Button = _overlay_root.find_child("CloseButton", true, false) as Button
	if close_btn != null:
		close_btn.pressed.connect(close_map)

	var zoom_in_btn: Button = _overlay_root.find_child("ZoomInButton", true, false) as Button
	if zoom_in_btn != null:
		zoom_in_btn.pressed.connect(func() -> void:
			if _map_canvas != null:
				_map_canvas.adjust_zoom(1.3)
		)

	var zoom_out_btn: Button = _overlay_root.find_child("ZoomOutButton", true, false) as Button
	if zoom_out_btn != null:
		zoom_out_btn.pressed.connect(func() -> void:
			if _map_canvas != null:
				_map_canvas.adjust_zoom(1.0 / 1.3)
		)

	var reset_btn: Button = _overlay_root.find_child("ResetViewButton", true, false) as Button
	if reset_btn != null:
		reset_btn.pressed.connect(func() -> void:
			if _map_canvas != null:
				_map_canvas.reset_view()
		)

	var cbd_btn: Button = _overlay_root.find_child("FocusCbdButton", true, false) as Button
	if cbd_btn != null:
		cbd_btn.pressed.connect(func() -> void:
			if _map_canvas != null:
				_map_canvas.focus_world_pos(Vector3.ZERO, 3.2)
		)

	# Wire sidebar filters & list
	if _search_input != null:
		_search_input.text_changed.connect(_on_search_changed)

	if _district_filter != null:
		_district_filter.item_selected.connect(_on_district_selected)

	if _landmark_list != null:
		_landmark_list.item_selected.connect(_on_list_item_selected)
		_landmark_list.item_activated.connect(_on_list_item_activated)

	if _teleport_button != null:
		_teleport_button.pressed.connect(teleport_to_selected)

	# Build District Region Filter Buttons (All, CBD, North, West, South/Mbare, East)
	var region_flow: Container = _overlay_root.find_child("DistrictFilterFlow", true, false) as Container
	if region_flow != null:
		for child: Node in region_flow.get_children():
			child.queue_free()
		_region_buttons.clear()
		for rname: String in DISTRICT_REGIONS:
			var rbtn := Button.new()
			rbtn.text = rname
			rbtn.toggle_mode = true
			rbtn.button_pressed = (rname == _active_region)
			rbtn.custom_minimum_size = Vector2(0, 30)
			rbtn.add_theme_font_size_override("font_size", 12)
			rbtn.pressed.connect(_on_region_clicked.bind(rname))
			region_flow.add_child(rbtn)
			_region_buttons[rname] = rbtn

	# Build category filter pills
	var cat_flow: Container = _overlay_root.find_child("CategoryFlow", true, false) as Container
	if cat_flow != null:
		for child: Node in cat_flow.get_children():
			child.queue_free()
		_category_buttons.clear()
		for spec: Dictionary in FILTER_CATEGORIES:
			var cid: String = str(spec["id"])
			var btn := Button.new()
			btn.text = str(spec["label"])
			btn.toggle_mode = true
			btn.button_pressed = (cid == _active_category)
			btn.custom_minimum_size = Vector2(0, 26)
			btn.add_theme_font_size_override("font_size", 11)
			btn.pressed.connect(_on_category_clicked.bind(cid))
			cat_flow.add_child(btn)
			_category_buttons[cid] = btn

	_apply_theme_polish()


func _apply_theme_polish() -> void:
	var panel_names: Array[String] = ["HeaderPanel", "MapPanel", "SidebarPanel"]
	for pname: String in panel_names:
		var panel: PanelContainer = _overlay_root.find_child(pname, true, false) as PanelContainer
		if panel != null:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.075, 0.095, 0.125, 0.94)
			sb.border_color = Color(0.24, 0.30, 0.38, 0.9)
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(8)
			sb.content_margin_left = 12
			sb.content_margin_right = 12
			sb.content_margin_top = 10
			sb.content_margin_bottom = 10
			panel.add_theme_stylebox_override("panel", sb)

	# Style regional district filter pills with gold active highlight
	var reg_normal := StyleBoxFlat.new()
	reg_normal.bg_color = Color(0.11, 0.14, 0.19, 0.95)
	reg_normal.border_color = Color(0.26, 0.33, 0.43, 0.9)
	reg_normal.set_border_width_all(1)
	reg_normal.set_corner_radius_all(5)
	reg_normal.content_margin_left = 10
	reg_normal.content_margin_right = 10
	reg_normal.content_margin_top = 4
	reg_normal.content_margin_bottom = 4

	var reg_pressed := StyleBoxFlat.new()
	reg_pressed.bg_color = Color(0.88, 0.64, 0.16, 1.0)
	reg_pressed.border_color = Color(1.0, 0.82, 0.38, 1.0)
	reg_pressed.set_border_width_all(1)
	reg_pressed.set_corner_radius_all(5)
	reg_pressed.content_margin_left = 10
	reg_pressed.content_margin_right = 10
	reg_pressed.content_margin_top = 4
	reg_pressed.content_margin_bottom = 4

	for rname: String in _region_buttons.keys():
		var rb: Button = _region_buttons[rname] as Button
		if rb != null:
			rb.add_theme_stylebox_override("normal", reg_normal)
			rb.add_theme_stylebox_override("pressed", reg_pressed)
			rb.add_theme_color_override("font_color", Color(0.84, 0.89, 0.96, 1.0))
			rb.add_theme_color_override("font_pressed_color", Color(0.05, 0.07, 0.10, 1.0))

	if _info_card != null:
		var card_sb := StyleBoxFlat.new()
		card_sb.bg_color = Color(0.06, 0.08, 0.11, 0.96)
		card_sb.border_color = Color(0.95, 0.72, 0.25, 0.85)
		card_sb.set_border_width_all(2)
		card_sb.set_corner_radius_all(10)
		card_sb.content_margin_left = 14
		card_sb.content_margin_right = 14
		card_sb.content_margin_top = 12
		card_sb.content_margin_bottom = 12
		_info_card.add_theme_stylebox_override("panel", card_sb)

	if _teleport_button != null:
		var btn_sb := StyleBoxFlat.new()
		btn_sb.bg_color = Color(0.88, 0.64, 0.16, 1.0)
		btn_sb.set_corner_radius_all(6)
		btn_sb.content_margin_left = 14
		btn_sb.content_margin_right = 14
		btn_sb.content_margin_top = 8
		btn_sb.content_margin_bottom = 8
		var btn_hover := btn_sb.duplicate() as StyleBoxFlat
		btn_hover.bg_color = Color(0.98, 0.74, 0.24, 1.0)
		_teleport_button.add_theme_stylebox_override("normal", btn_sb)
		_teleport_button.add_theme_stylebox_override("hover", btn_hover)
		_teleport_button.add_theme_stylebox_override("pressed", btn_sb)
		_teleport_button.add_theme_color_override("font_color", Color(0.06, 0.07, 0.09, 1.0))
		_teleport_button.add_theme_color_override("font_hover_color", Color(0.04, 0.05, 0.07, 1.0))

	if _landmark_list != null:
		var list_sb := StyleBoxFlat.new()
		list_sb.bg_color = Color(0.05, 0.065, 0.09, 0.95)
		list_sb.border_color = Color(0.20, 0.25, 0.33, 0.8)
		list_sb.set_border_width_all(1)
		list_sb.set_corner_radius_all(6)
		_landmark_list.add_theme_stylebox_override("panel", list_sb)


func _build_default_ui_tree() -> Control:
	# Fallback programmatic UI builder if script is added without v3_teleport_map.tscn
	var root := Control.new()
	root.name = "OverlayRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.03, 0.04, 0.06, 0.85)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	root.add_child(margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 12)
	margin.add_child(main_vbox)

	# Header
	var header_panel := PanelContainer.new()
	header_panel.name = "HeaderPanel"
	main_vbox.add_child(header_panel)

	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 12)
	header_panel.add_child(header_hbox)

	var title := Label.new()
	title.text = "HARARE FAST TRAVEL MAP"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.96, 0.76, 0.28, 1.0))
	header_hbox.add_child(title)

	var status := Label.new()
	status.name = "PlayerStatusLabel"
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_theme_font_size_override("font_size", 13)
	status.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92, 1.0))
	header_hbox.add_child(status)

	for btn_def: Array in [
		["ZoomOutButton", " - "],
		["ZoomInButton", " + "],
		["FocusCbdButton", "CBD Zoom"],
		["ResetViewButton", "Full City"],
		["CloseButton", "Close [Q / Esc]"],
	]:
		var b := Button.new()
		b.name = str(btn_def[0])
		b.text = str(btn_def[1])
		header_hbox.add_child(b)

	# Split body
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 14)
	main_vbox.add_child(body_hbox)

	# Left map panel
	var map_panel := PanelContainer.new()
	map_panel.name = "MapPanel"
	map_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_panel.size_flags_stretch_ratio = 2.4
	body_hbox.add_child(map_panel)

	var canvas_host := Control.new()
	canvas_host.name = "MapCanvasHost"
	canvas_host.clip_contents = true
	map_panel.add_child(canvas_host)

	# Info card anchored bottom-right of map
	var info_card := PanelContainer.new()
	info_card.name = "InfoCard"
	info_card.anchor_left = 1.0
	info_card.anchor_top = 1.0
	info_card.anchor_right = 1.0
	info_card.anchor_bottom = 1.0
	info_card.offset_left = -370
	info_card.offset_top = -212
	info_card.offset_right = -14
	info_card.offset_bottom = -14
	canvas_host.add_child(info_card)

	var info_vbox := VBoxContainer.new()
	info_vbox.add_theme_constant_override("separation", 6)
	info_card.add_child(info_vbox)

	var info_title := Label.new()
	info_title.name = "InfoTitle"
	info_title.add_theme_font_size_override("font_size", 17)
	info_title.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85, 1.0))
	info_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_vbox.add_child(info_title)

	var info_meta := Label.new()
	info_meta.name = "InfoMeta"
	info_meta.add_theme_font_size_override("font_size", 12)
	info_meta.add_theme_color_override("font_color", Color(0.95, 0.74, 0.30, 1.0))
	info_vbox.add_child(info_meta)

	var info_desc := Label.new()
	info_desc.name = "InfoDesc"
	info_desc.add_theme_font_size_override("font_size", 12)
	info_desc.add_theme_color_override("font_color", Color(0.80, 0.85, 0.90, 1.0))
	info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_vbox.add_child(info_desc)

	var info_coords := Label.new()
	info_coords.name = "InfoCoords"
	info_coords.add_theme_font_size_override("font_size", 11)
	info_coords.add_theme_color_override("font_color", Color(0.58, 0.68, 0.78, 1.0))
	info_vbox.add_child(info_coords)

	var tp_btn := Button.new()
	tp_btn.name = "TeleportButton"
	tp_btn.text = "Teleport Here  [Enter]"
	info_vbox.add_child(tp_btn)

	# Right sidebar
	var side_panel := PanelContainer.new()
	side_panel.name = "SidebarPanel"
	side_panel.custom_minimum_size = Vector2(360, 0)
	side_panel.size_flags_horizontal = Control.SIZE_FILL
	body_hbox.add_child(side_panel)

	var side_vbox := VBoxContainer.new()
	side_vbox.add_theme_constant_override("separation", 8)
	side_panel.add_child(side_vbox)

	var region_label := Label.new()
	region_label.text = "DISTRICT REGION"
	region_label.add_theme_font_size_override("font_size", 11)
	region_label.add_theme_color_override("font_color", Color(0.62, 0.72, 0.84, 1.0))
	side_vbox.add_child(region_label)

	var region_flow := HFlowContainer.new()
	region_flow.name = "DistrictFilterFlow"
	region_flow.add_theme_constant_override("h_separation", 4)
	region_flow.add_theme_constant_override("v_separation", 4)
	side_vbox.add_child(region_flow)

	var search := LineEdit.new()
	search.name = "SearchInput"
	search.placeholder_text = "Search Harare landmarks, rail, airport..."
	search.clear_button_enabled = true
	side_vbox.add_child(search)

	var dist_opt := OptionButton.new()
	dist_opt.name = "DistrictFilter"
	side_vbox.add_child(dist_opt)

	var cat_flow := HFlowContainer.new()
	cat_flow.name = "CategoryFlow"
	cat_flow.add_theme_constant_override("h_separation", 4)
	cat_flow.add_theme_constant_override("v_separation", 4)
	side_vbox.add_child(cat_flow)

	var cnt := Label.new()
	cnt.name = "CountLabel"
	cnt.add_theme_font_size_override("font_size", 12)
	cnt.add_theme_color_override("font_color", Color(0.65, 0.74, 0.84, 1.0))
	side_vbox.add_child(cnt)

	var list := ItemList.new()
	list.name = "LandmarkList"
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.allow_reselect = true
	side_vbox.add_child(list)

	return root


func _set_overlay_visible(flag: bool) -> void:
	visible = flag
	if _overlay_root != null:
		_overlay_root.visible = flag


# =============================================================================
# Filtering, Live Distance & Selection
# =============================================================================

func _populate_district_dropdown() -> void:
	if _district_filter == null:
		return
	_district_filter.clear()
	_district_filter.add_item("All Districts")
	var seen: Dictionary = {}
	var names: Array[String] = []
	for lm: Dictionary in _landmarks:
		if _active_region != "All" and str(lm.get("region", "")) != _active_region:
			continue
		var dname: String = str(lm.get("district", ""))
		if not dname.is_empty() and not seen.has(dname):
			seen[dname] = true
			names.append(dname)
	names.sort()
	for dname: String in names:
		_district_filter.add_item(dname)


func _apply_filters() -> void:
	_filtered_landmarks.clear()
	var q: String = _search_query.strip_edges().to_lower()
	for lm: Dictionary in _landmarks:
		if _active_region != "All" and str(lm.get("region", "")) != _active_region:
			continue
		if _active_category != "all" and str(lm.get("category", "")) != _active_category:
			continue
		if _active_district != "All Districts" and str(lm.get("district", "")) != _active_district:
			continue
		if not q.is_empty():
			var hay: String = (
				str(lm.get("name", "")) + " " +
				str(lm.get("district", "")) + " " +
				str(lm.get("region", "")) + " " +
				str(lm.get("category", "")) + " " +
				str(lm.get("description", ""))
			).to_lower()
			if not hay.contains(q):
				continue
		_filtered_landmarks.append(lm)

	_rebuild_landmark_list()

	if _count_label != null:
		var region_tag: String = "" if _active_region == "All" else " [%s]" % _active_region
		_count_label.text = "Showing %d of %d Harare locations%s" % [
			_filtered_landmarks.size(),
			_landmarks.size(),
			region_tag,
		]

	if _map_canvas != null:
		_map_canvas.set_visible_landmarks(_filtered_landmarks)


func _rebuild_landmark_list() -> void:
	if _landmark_list == null:
		return
	_landmark_list.clear()
	var selected_id: String = str(_selected_landmark.get("id", ""))
	for i: int in _filtered_landmarks.size():
		var lm: Dictionary = _filtered_landmarks[i]
		var dist_m_str: String = _format_distance_meters(_landmark_spawn_pos(lm))
		var label: String = "%s  [%s]  —  %s" % [
			str(lm.get("name", "")),
			dist_m_str,
			str(lm.get("district", "")),
		]
		_landmark_list.add_item(label)
		var cat: String = str(lm.get("category", "landmark"))
		var col: Color = CATEGORY_COLORS.get(cat, Color.WHITE)
		_landmark_list.set_item_custom_fg_color(i, col.lerp(Color.WHITE, 0.35))
		if str(lm.get("id", "")) == selected_id:
			_landmark_list.select(i)


func _refresh_live_distances() -> void:
	if _landmark_list != null and _landmark_list.item_count == _filtered_landmarks.size():
		for i: int in _filtered_landmarks.size():
			var lm: Dictionary = _filtered_landmarks[i]
			var dist_m_str: String = _format_distance_meters(_landmark_spawn_pos(lm))
			var label: String = "%s  [%s]  —  %s" % [
				str(lm.get("name", "")),
				dist_m_str,
				str(lm.get("district", "")),
			]
			_landmark_list.set_item_text(i, label)
	if not _selected_landmark.is_empty():
		_update_info_card(_selected_landmark)


func _select_landmark(lm: Dictionary, pan_to_pin: bool) -> void:
	_selected_landmark = lm
	if _map_canvas != null:
		_map_canvas.selected_id = str(lm.get("id", ""))
		if pan_to_pin:
			_map_canvas.focus_world_pos(_landmark_world_pos(lm), maxf(_map_canvas.zoom, 1.35))
		else:
			_map_canvas.queue_redraw()

	# Sync sidebar selection
	if _landmark_list != null:
		var sid: String = str(lm.get("id", ""))
		for i: int in _filtered_landmarks.size():
			if str(_filtered_landmarks[i].get("id", "")) == sid:
				_landmark_list.select(i)
				_landmark_list.ensure_current_is_visible()
				break

	_update_info_card(lm)
	landmark_selected.emit(lm.duplicate(true))


func _update_info_card(lm: Dictionary) -> void:
	if _info_card == null:
		return
	if lm.is_empty():
		_info_card.visible = false
		return
	_info_card.visible = true
	var sp: Vector3 = _landmark_spawn_pos(lm)
	if _info_title != null:
		_info_title.text = str(lm.get("name", "Unknown"))
	if _info_meta != null:
		_info_meta.text = "%s (%s)  ·  %s  ·  %s away" % [
			str(lm.get("district", "Harare")),
			str(lm.get("region", "CBD")),
			str(lm.get("category", "landmark")).to_upper(),
			_format_distance_meters(sp),
		]
	if _info_desc != null:
		_info_desc.text = str(lm.get("description", ""))
	if _info_coords != null:
		_info_coords.text = "Safe Spawn: X %.0fm, Y %.1fm, Z %.0fm  |  Facing %.0f°" % [
			sp.x, sp.y, sp.z, float(lm.get("yaw_deg", 0.0)),
		]


func _update_player_status_label() -> void:
	if _player_status_label == null:
		return
	var nearest: String = _find_nearest_district(_player_world_pos)
	_player_status_label.text = "Player: %s  (X %.0fm, Z %.0fm)" % [
		nearest, _player_world_pos.x, _player_world_pos.z,
	]


func _find_nearest_district(pos: Vector3) -> String:
	var best_name: String = "Harare"
	var best_d2: float = INF
	for lm: Dictionary in _landmarks:
		var wp: Vector3 = _landmark_world_pos(lm)
		var dx: float = wp.x - pos.x
		var dz: float = wp.z - pos.z
		var d2: float = dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best_name = str(lm.get("district", "Harare"))
	return best_name


func _landmark_world_pos(lm: Dictionary) -> Vector3:
	var wp: Array = lm.get("world_pos", [0.0, 0.5, 0.0])
	if wp.size() >= 3:
		return Vector3(float(wp[0]), float(wp[1]), float(wp[2]))
	return Vector3.ZERO


func _landmark_spawn_pos(lm: Dictionary) -> Vector3:
	var sp: Variant = lm.get("spawn_pos", null)
	if sp is Array and (sp as Array).size() >= 3:
		var spa: Array = sp as Array
		return Vector3(float(spa[0]), float(spa[1]), float(spa[2]))
	var wp: Vector3 = _landmark_world_pos(lm)
	var off: Variant = lm.get("spawn_offset", null)
	if off is Array and (off as Array).size() >= 3:
		var oa: Array = off as Array
		return Vector3(wp.x + float(oa[0]), maxf(wp.y, float(oa[1])), wp.z + float(oa[2]))
	return wp


func _format_distance_meters(target: Vector3) -> String:
	var meters: int = int(round(Vector2(target.x - _player_world_pos.x, target.z - _player_world_pos.z).length()))
	var s: String = str(meters)
	var out: String = ""
	var n: int = s.length()
	for i: int in n:
		if i > 0 and (n - i) % 3 == 0:
			out += ","
		out += s[i]
	return "%s m" % out


# =============================================================================
# UI Callbacks
# =============================================================================

func _on_region_clicked(region_name: String) -> void:
	_active_region = region_name
	_active_district = "All Districts"
	for rname: String in _region_buttons.keys():
		var rb: Button = _region_buttons[rname] as Button
		if rb != null:
			rb.button_pressed = (rname == region_name)
	_populate_district_dropdown()
	_apply_filters()
	if _map_canvas != null:
		if region_name == "All":
			_map_canvas.reset_view()
		elif region_name == "CBD":
			_map_canvas.focus_world_pos(Vector3.ZERO, 3.0)
		elif not _filtered_landmarks.is_empty():
			var centroid: Vector3 = Vector3.ZERO
			for lm: Dictionary in _filtered_landmarks:
				centroid += _landmark_world_pos(lm)
			centroid /= float(_filtered_landmarks.size())
			_map_canvas.focus_world_pos(centroid, 1.55)


func _on_search_changed(new_text: String) -> void:
	_search_query = new_text
	_apply_filters()


func _on_district_selected(idx: int) -> void:
	if _district_filter == null:
		return
	_active_district = _district_filter.get_item_text(idx)
	_apply_filters()
	if not _filtered_landmarks.is_empty():
		_select_landmark(_filtered_landmarks[0], true)


func _on_category_clicked(category_id: String) -> void:
	_active_category = category_id
	for cid: String in _category_buttons.keys():
		var b: Button = _category_buttons[cid] as Button
		if b != null:
			b.button_pressed = (cid == category_id)
	_apply_filters()


func _on_list_item_selected(index: int) -> void:
	if index >= 0 and index < _filtered_landmarks.size():
		_select_landmark(_filtered_landmarks[index], true)


func _on_list_item_activated(index: int) -> void:
	if index >= 0 and index < _filtered_landmarks.size():
		_select_landmark(_filtered_landmarks[index], false)
		teleport_to_selected()


func _on_canvas_pin_clicked(lm: Dictionary) -> void:
	_select_landmark(lm, false)


func _on_canvas_pin_double_clicked(lm: Dictionary) -> void:
	_select_landmark(lm, false)
	teleport_to_selected()


# =============================================================================
# Custom 2D Interactive Harare Cartographic Canvas
# =============================================================================

class HarareMapCanvas extends Control:
	signal pin_clicked(landmark: Dictionary)
	signal pin_double_clicked(landmark: Dictionary)

	var world_bounds: Dictionary = {
		"min_x": -14800.0,
		"max_x": 17200.0,
		"min_z": -13200.0,
		"max_z": 12800.0,
	}
	var district_zones: Array[Dictionary] = []
	var arterial_roads: Array[Dictionary] = []
	var rail_lines: Array[Dictionary] = []
	var all_landmarks: Array[Dictionary] = []
	var visible_landmarks: Array[Dictionary] = []
	var category_colors: Dictionary = {}

	var selected_id: String = ""
	var hovered_landmark: Dictionary = {}
	var player_world_pos: Vector3 = Vector3.ZERO
	var player_yaw_deg: float = 0.0

	var zoom: float = 1.0
	var pan_offset: Vector2 = Vector2.ZERO

	var _is_dragging: bool = false
	var _drag_moved: bool = false
	var _drag_start_pos: Vector2 = Vector2.ZERO
	var _pan_start_offset: Vector2 = Vector2.ZERO
	var _mouse_pos: Vector2 = Vector2.ZERO
	var _pulse_time: float = 0.0

	func configure(
		bounds: Dictionary,
		zones: Array[Dictionary],
		roads: Array[Dictionary],
		rails: Array[Dictionary],
		landmarks: Array[Dictionary],
		cat_colors: Dictionary = {}
	) -> void:
		world_bounds = bounds
		district_zones = zones
		arterial_roads = roads
		rail_lines = rails
		all_landmarks = landmarks
		category_colors = cat_colors
		visible_landmarks = landmarks.duplicate()
		queue_redraw()

	func set_visible_landmarks(landmarks: Array[Dictionary]) -> void:
		visible_landmarks = landmarks.duplicate()
		queue_redraw()

	func advance_animation(delta: float) -> void:
		_pulse_time += delta
		queue_redraw()

	func adjust_zoom(factor: float, pivot: Vector2 = Vector2(-1.0, -1.0)) -> void:
		var old_zoom: float = zoom
		zoom = clampf(zoom * factor, 0.75, 5.5)
		if pivot.x >= 0.0 and old_zoom > 0.0:
			var center: Vector2 = size * 0.5
			var rel: Vector2 = pivot - center - pan_offset
			pan_offset -= rel * (zoom / old_zoom - 1.0)
		queue_redraw()

	func reset_view() -> void:
		zoom = 1.0
		pan_offset = Vector2.ZERO
		queue_redraw()

	func focus_world_pos(wpos: Vector3, target_zoom: float = 1.6) -> void:
		zoom = clampf(target_zoom, 0.75, 5.5)
		var base_pt: Vector2 = _world_to_base_screen(wpos.x, wpos.z)
		var center: Vector2 = size * 0.5
		pan_offset = -(base_pt - center) * zoom
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			_mouse_pos = mb.position
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				adjust_zoom(1.18, mb.position)
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				adjust_zoom(1.0 / 1.18, mb.position)
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					var hit: Dictionary = _pick_pin(mb.position)
					if mb.double_click and not hit.is_empty():
						pin_double_clicked.emit(hit)
						accept_event()
						return
					_is_dragging = true
					_drag_moved = false
					_drag_start_pos = mb.position
					_pan_start_offset = pan_offset
					accept_event()
				else:
					var was_click: bool = _is_dragging and not _drag_moved
					_is_dragging = false
					if was_click:
						var hit_up: Dictionary = _pick_pin(mb.position)
						if not hit_up.is_empty():
							pin_clicked.emit(hit_up)
					accept_event()
			elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
				_is_dragging = mb.pressed
				_drag_moved = true
				_drag_start_pos = mb.position
				_pan_start_offset = pan_offset
				accept_event()

		elif event is InputEventMouseMotion:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			_mouse_pos = mm.position
			if _is_dragging:
				var delta_v: Vector2 = mm.position - _drag_start_pos
				if delta_v.length() > 5.0:
					_drag_moved = true
				if _drag_moved:
					pan_offset = _pan_start_offset + delta_v
			hovered_landmark = _pick_pin(mm.position)
			mouse_default_cursor_shape = (
				Control.CURSOR_POINTING_HAND if not hovered_landmark.is_empty()
				else Control.CURSOR_DRAG if _is_dragging
				else Control.CURSOR_ARROW
			)
			queue_redraw()

	func _world_to_base_screen(wx: float, wz: float) -> Vector2:
		var min_x: float = float(world_bounds.get("min_x", -14800.0))
		var max_x: float = float(world_bounds.get("max_x", 17200.0))
		var min_z: float = float(world_bounds.get("min_z", -13200.0))
		var max_z: float = float(world_bounds.get("max_z", 12800.0))

		var pad: float = 36.0
		var usable: Vector2 = Vector2(maxf(size.x - pad * 2.0, 64.0), maxf(size.y - pad * 2.0, 64.0))
		var span_x: float = maxf(max_x - min_x, 1.0)
		var span_z: float = maxf(max_z - min_z, 1.0)
		var scale_px_per_m: float = minf(usable.x / span_x, usable.y / span_z)

		var map_px_size := Vector2(span_x * scale_px_per_m, span_z * scale_px_per_m)
		var origin_px: Vector2 = (size - map_px_size) * 0.5
		return Vector2(
			origin_px.x + (wx - min_x) * scale_px_per_m,
			origin_px.y + (wz - min_z) * scale_px_per_m
		)

	func _world_to_screen(wx: float, wz: float) -> Vector2:
		var base_pt: Vector2 = _world_to_base_screen(wx, wz)
		var center: Vector2 = size * 0.5
		return center + (base_pt - center) * zoom + pan_offset

	func _pixels_per_metre() -> float:
		var min_x: float = float(world_bounds.get("min_x", -14800.0))
		var max_x: float = float(world_bounds.get("max_x", 17200.0))
		var min_z: float = float(world_bounds.get("min_z", -13200.0))
		var max_z: float = float(world_bounds.get("max_z", 12800.0))
		var pad: float = 36.0
		var usable: Vector2 = Vector2(maxf(size.x - pad * 2.0, 64.0), maxf(size.y - pad * 2.0, 64.0))
		return minf(usable.x / maxf(max_x - min_x, 1.0), usable.y / maxf(max_z - min_z, 1.0)) * zoom

	func _pick_pin(screen_pos: Vector2) -> Dictionary:
		var best: Dictionary = {}
		var best_dist: float = 16.0
		for lm: Dictionary in visible_landmarks:
			var wp: Array = lm.get("world_pos", [0.0, 0.0, 0.0])
			if wp.size() < 3:
				continue
			var sp: Vector2 = _world_to_screen(float(wp[0]), float(wp[2]))
			var d: float = sp.distance_to(screen_pos)
			if d < best_dist:
				best_dist = d
				best = lm
		return best

	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font
		# 1. Cartographic background
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.055, 0.072, 0.098, 1.0), true)

		# 2. Subtle 2 km coordinate grid
		var grid_col := Color(0.14, 0.19, 0.26, 0.42)
		var major_col := Color(0.22, 0.29, 0.38, 0.55)
		for gx_km: int in range(-14, 18, 2):
			var wx: float = float(gx_km) * 1000.0
			var a: Vector2 = _world_to_screen(wx, -13500.0)
			var b: Vector2 = _world_to_screen(wx, 13000.0)
			draw_line(a, b, major_col if gx_km == 0 else grid_col, 1.5 if gx_km == 0 else 1.0)
		for gz_km: int in range(-12, 14, 2):
			var wz: float = float(gz_km) * 1000.0
			var a2: Vector2 = _world_to_screen(-15000.0, wz)
			var b2: Vector2 = _world_to_screen(17500.0, wz)
			draw_line(a2, b2, major_col if gz_km == 0 else grid_col, 1.5 if gz_km == 0 else 1.0)

		# 3. District zones (soft translucent regions + crisp labels)
		var ppm: float = _pixels_per_metre()
		for zone: Dictionary in district_zones:
			var zwp: Array = zone.get("world_pos", [0.0, 0.0, 0.0])
			if zwp.size() < 3:
				continue
			var center_px: Vector2 = _world_to_screen(float(zwp[0]), float(zwp[2]))
			var rad_px: float = maxf(float(zone.get("radius_m", 1800.0)) * ppm, 18.0)
			var zcol: Color = Color.from_string(str(zone.get("color", "#63C7B2")), Color(0.4, 0.7, 0.7))
			draw_circle(center_px, rad_px, Color(zcol.r, zcol.g, zcol.b, 0.085))
			draw_arc(center_px, rad_px, 0.0, TAU, 36, Color(zcol.r, zcol.g, zcol.b, 0.28), 1.2, true)
			var zlabel: String = str(zone.get("name", "")).to_upper()
			var label_size: int = 11 if zoom >= 1.2 else 10
			var text_w: float = font.get_string_size(zlabel, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size).x
			draw_string_outline(
				font,
				center_px + Vector2(-text_w * 0.5, -rad_px * 0.42),
				zlabel,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				label_size,
				3,
				Color(0.03, 0.04, 0.06, 0.85)
			)
			draw_string(
				font,
				center_px + Vector2(-text_w * 0.5, -rad_px * 0.42),
				zlabel,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				label_size,
				Color(zcol.r, zcol.g, zcol.b, 0.78)
			)

		# 4. Subtle NRZ Rail Lines & RGM Airport Runway Overlay
		for rail: Dictionary in rail_lines:
			_draw_rail_or_runway(font, rail)

		# 5. Major Arterial Roads (casing + highlight + labels)
		for road: Dictionary in arterial_roads:
			var rpts: Array = road.get("world_points", [])
			if rpts.size() < 2:
				continue
			var poly := PackedVector2Array()
			for p: Variant in rpts:
				if p is Array and (p as Array).size() >= 3:
					var pa: Array = p as Array
					poly.append(_world_to_screen(float(pa[0]), float(pa[2])))
			if poly.size() < 2:
				continue
			var rcol: Color = Color.from_string(str(road.get("color", "#F5B841")), Color(0.95, 0.75, 0.3))
			var rw: float = float(road.get("width", 2.5)) * clampf(zoom * 0.72, 0.85, 2.2)
			draw_polyline(poly, Color(0.02, 0.03, 0.05, 0.88), rw + 2.6, true)
			draw_polyline(poly, Color(rcol.r, rcol.g, rcol.b, 0.82), rw, true)

			var mid_idx: int = poly.size() / 2
			var label_pt: Vector2 = poly[mid_idx]
			var rname: String = str(road.get("name", ""))
			draw_string_outline(font, label_pt + Vector2(6, -6), rname, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color(0.02, 0.03, 0.05, 0.92))
			draw_string(font, label_pt + Vector2(6, -6), rname, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, rcol.lerp(Color.WHITE, 0.25))

		# 6. Landmark Pins
		var hover_id: String = str(hovered_landmark.get("id", ""))
		for lm: Dictionary in visible_landmarks:
			var wp: Array = lm.get("world_pos", [0.0, 0.0, 0.0])
			if wp.size() < 3:
				continue
			var sp: Vector2 = _world_to_screen(float(wp[0]), float(wp[2]))
			if sp.x < -30.0 or sp.x > size.x + 30.0 or sp.y < -30.0 or sp.y > size.y + 30.0:
				continue
			var lid: String = str(lm.get("id", ""))
			var cat: String = str(lm.get("category", "landmark"))
			var col: Color = category_colors.get(cat, Color.WHITE)
			var is_selected: bool = (lid == selected_id)
			var is_hovered: bool = (lid == hover_id)
			var is_major_hub: bool = (lid == "harare_railway_station_nrz" or lid == "rgm_airport" or lid == "cbd_origin")
			var radius: float = 5.5
			if cat == "district" or cat == "landmark" or is_major_hub:
				radius = 6.8
			if is_hovered:
				radius += 2.5
			if is_selected:
				radius += 2.0
				var pulse_r: float = radius + 5.0 + sin(_pulse_time * 5.0) * 3.5
				draw_arc(sp, pulse_r, 0.0, TAU, 28, Color(1.0, 0.85, 0.30, 0.85), 2.2, true)

			draw_circle(sp + Vector2(1.5, 1.5), radius + 1.0, Color(0.0, 0.0, 0.0, 0.6))
			draw_circle(sp, radius + 1.4, Color(0.05, 0.07, 0.10, 1.0))
			draw_circle(sp, radius, col)
			draw_circle(sp, radius * 0.38, Color(1.0, 1.0, 1.0, 0.9))

			var show_label: bool = is_selected or is_hovered or is_major_hub or zoom >= 2.0 or (zoom >= 1.15 and (cat == "landmark" or cat == "transport"))
			if show_label and not is_hovered:
				var pname: String = str(lm.get("name", ""))
				var fs: int = 12 if is_selected else 10
				draw_string_outline(font, sp + Vector2(radius + 5.0, 4.0), pname, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0.02, 0.03, 0.05, 0.92))
				draw_string(font, sp + Vector2(radius + 5.0, 4.0), pname, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.96, 0.82, 1.0) if is_selected else Color(0.88, 0.92, 0.96, 0.92))

		# 7. Live Player Position Marker
		var player_sp: Vector2 = _world_to_screen(player_world_pos.x, player_world_pos.z)
		var radar_r: float = 12.0 + fmod(_pulse_time * 18.0, 18.0)
		var radar_alpha: float = clampf(1.0 - (radar_r - 12.0) / 18.0, 0.0, 0.75)
		draw_arc(player_sp, radar_r, 0.0, TAU, 28, Color(0.20, 0.92, 1.0, radar_alpha), 2.0, true)
		var yaw_rad: float = deg_to_rad(-player_yaw_deg)
		var fwd := Vector2(sin(yaw_rad), -cos(yaw_rad))
		var right := Vector2(fwd.y, -fwd.x)
		var chevron := PackedVector2Array([
			player_sp + fwd * 11.0,
			player_sp - fwd * 7.0 + right * 7.0,
			player_sp - fwd * 3.0,
			player_sp - fwd * 7.0 - right * 7.0,
		])
		draw_colored_polygon(chevron, Color(0.20, 0.94, 1.0, 1.0))
		draw_string_outline(font, player_sp + Vector2(12, -10), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0.02, 0.04, 0.08, 0.95))
		draw_string(font, player_sp + Vector2(12, -10), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.35, 0.96, 1.0, 1.0))

		# 8. Compass Rose, Legend & Scale Bar
		_draw_compass_legend_and_scale(font, ppm)

		# 9. Hover Tooltip (always on top)
		if not hovered_landmark.is_empty():
			_draw_hover_tooltip(font, hovered_landmark)

	func _draw_rail_or_runway(font: Font, rail: Dictionary) -> void:
		var rpts: Array = rail.get("world_points", [])
		if rpts.size() < 2:
			return
		var poly := PackedVector2Array()
		for p: Variant in rpts:
			if p is Array and (p as Array).size() >= 3:
				var pa: Array = p as Array
				poly.append(_world_to_screen(float(pa[0]), float(pa[2])))
		if poly.size() < 2:
			return

		var kind: String = str(rail.get("kind", "rail"))
		var rcol: Color = Color.from_string(str(rail.get("color", "#CBD5E1")), Color(0.78, 0.84, 0.90))
		if kind == "runway":
			var rw: float = float(rail.get("width", 3.4)) * clampf(zoom, 1.0, 2.5)
			draw_polyline(poly, Color(0.08, 0.12, 0.18, 0.95), rw + 4.0, true)
			draw_polyline(poly, Color(rcol.r, rcol.g, rcol.b, 0.72), rw, true)
			# Centerline dashes
			for seg_i: int in range(poly.size() - 1):
				var a: Vector2 = poly[seg_i]
				var b: Vector2 = poly[seg_i + 1]
				var seg_len: float = a.distance_to(b)
				if seg_len < 4.0:
					continue
				var dir: Vector2 = (b - a) / seg_len
				var d: float = 2.0
				while d < seg_len - 4.0:
					draw_line(a + dir * d, a + dir * minf(d + 5.0, seg_len), Color(0.95, 0.98, 1.0, 0.9), 1.2, true)
					d += 10.0
		else:
			# Subtle NRZ railway track: thin rail spine + perpendicular sleeper ticks
			draw_polyline(poly, Color(0.02, 0.03, 0.05, 0.85), 3.4, true)
			draw_polyline(poly, Color(rcol.r, rcol.g, rcol.b, 0.58), 1.4, true)
			var step_px: float = clampf(10.0 / maxf(zoom * 0.7, 0.6), 6.0, 14.0)
			for seg_i: int in range(poly.size() - 1):
				var a2: Vector2 = poly[seg_i]
				var b2: Vector2 = poly[seg_i + 1]
				var seg_len2: float = a2.distance_to(b2)
				if seg_len2 < step_px:
					continue
				var dir2: Vector2 = (b2 - a2) / seg_len2
				var perp := Vector2(-dir2.y, dir2.x) * 3.4
				var t: float = step_px * 0.5
				while t < seg_len2:
					var mid: Vector2 = a2 + dir2 * t
					draw_line(mid - perp, mid + perp, Color(rcol.r, rcol.g, rcol.b, 0.48), 1.1, true)
					t += step_px

		var mid_pt: Vector2 = poly[poly.size() / 2]
		var label_txt: String = str(rail.get("name", ""))
		draw_string_outline(font, mid_pt + Vector2(6, 12), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, Color(0.02, 0.03, 0.05, 0.9))
		draw_string(font, mid_pt + Vector2(6, 12), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(rcol.r, rcol.g, rcol.b, 0.85))

	func _draw_compass_legend_and_scale(font: Font, ppm: float) -> void:
		# Compass rose (top-right)
		var comp := Vector2(size.x - 36.0, 36.0)
		draw_circle(comp, 20.0, Color(0.06, 0.08, 0.12, 0.85))
		draw_arc(comp, 20.0, 0.0, TAU, 24, Color(0.45, 0.55, 0.68, 0.7), 1.4, true)
		draw_line(comp + Vector2(0, 10), comp + Vector2(0, -11), Color(0.95, 0.35, 0.30, 1.0), 2.2, true)
		draw_string(font, comp + Vector2(-4.5, -13.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.85, 0.45, 1.0))

		# Compact road/rail/runway legend + dynamic scale bar (bottom-left)
		var km_bar: float = 5.0 if zoom < 1.2 else (2.0 if zoom < 2.5 else 1.0)
		var bar_px: float = km_bar * 1000.0 * ppm
		var origin := Vector2(18.0, size.y - 24.0)
		var box_w: float = maxf(bar_px + 24.0, 225.0)
		draw_rect(Rect2(origin - Vector2(8, 46), Vector2(box_w, 56.0)), Color(0.05, 0.07, 0.10, 0.84), true)
		draw_rect(Rect2(origin - Vector2(8, 46), Vector2(box_w, 56.0)), Color(0.22, 0.28, 0.36, 0.7), false, 1.0)

		# Legend row
		var ly: float = origin.y - 32.0
		draw_line(Vector2(origin.x, ly), Vector2(origin.x + 16.0, ly), Color(0.96, 0.72, 0.25, 0.9), 2.4, true)
		draw_string(font, Vector2(origin.x + 20.0, ly + 4.0), "Roads", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.84, 0.88, 0.94, 0.92))

		var rx: float = origin.x + 68.0
		draw_line(Vector2(rx, ly), Vector2(rx + 16.0, ly), Color(0.80, 0.84, 0.88, 0.75), 1.4, true)
		draw_line(Vector2(rx + 4.0, ly - 3.0), Vector2(rx + 4.0, ly + 3.0), Color(0.80, 0.84, 0.88, 0.75), 1.1, true)
		draw_line(Vector2(rx + 12.0, ly - 3.0), Vector2(rx + 12.0, ly + 3.0), Color(0.80, 0.84, 0.88, 0.75), 1.1, true)
		draw_string(font, Vector2(rx + 20.0, ly + 4.0), "NRZ Rail", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.84, 0.88, 0.94, 0.92))

		var ax: float = origin.x + 148.0
		draw_line(Vector2(ax, ly), Vector2(ax + 14.0, ly), Color(0.22, 0.74, 0.97, 0.9), 2.8, true)
		draw_string(font, Vector2(ax + 18.0, ly + 4.0), "Airport", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.84, 0.88, 0.94, 0.92))

		# Scale bar row
		draw_line(origin, origin + Vector2(bar_px, 0), Color(0.92, 0.95, 1.0, 0.9), 2.5)
		draw_line(origin + Vector2(0, -5), origin + Vector2(0, 5), Color(0.92, 0.95, 1.0, 0.9), 2.0)
		draw_line(origin + Vector2(bar_px, -5), origin + Vector2(bar_px, 5), Color(0.92, 0.95, 1.0, 0.9), 2.0)
		draw_string(font, origin + Vector2(0, -8), "%.0f km  ·  Zoom %.1fx" % [km_bar, zoom], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.85, 0.90, 0.96, 0.95))

	func _draw_hover_tooltip(font: Font, lm: Dictionary) -> void:
		var wp: Array = lm.get("world_pos", [0.0, 0.0, 0.0])
		var dist_m: int = 0
		if wp.size() >= 3:
			dist_m = int(round(Vector2(float(wp[0]) - player_world_pos.x, float(wp[2]) - player_world_pos.z).length()))
		var title: String = str(lm.get("name", ""))
		var sub: String = "%s (%s)  ·  %d m away" % [
			str(lm.get("district", "")),
			str(lm.get("region", "CBD")),
			dist_m,
		]
		var hint: String = "Click to inspect · Double-click to teleport"
		var w1: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var w2: float = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var w3: float = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var box_w: float = maxf(maxf(w1, w2), w3) + 22.0
		var box_h: float = 60.0
		var pos: Vector2 = _mouse_pos + Vector2(16.0, -box_h - 8.0)
		if pos.x + box_w > size.x - 10.0:
			pos.x = _mouse_pos.x - box_w - 14.0
		if pos.y < 10.0:
			pos.y = _mouse_pos.y + 18.0
		var rect := Rect2(pos, Vector2(box_w, box_h))
		draw_rect(rect, Color(0.05, 0.07, 0.10, 0.96), true)
		draw_rect(rect, Color(0.95, 0.72, 0.25, 0.9), false, 1.5)
		draw_string(font, pos + Vector2(10, 18), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.96, 0.84, 1.0))
		draw_string(font, pos + Vector2(10, 35), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.74, 0.30, 1.0))
		draw_string(font, pos + Vector2(10, 50), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.68, 0.76, 0.85, 0.95))
