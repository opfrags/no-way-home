extends CanvasLayer
## =============================================================================
## No Way Home (V4 — Full Harare Edition) — 33-District Interactive Teleport Map
## -----------------------------------------------------------------------------
## Full-screen fast-travel & cartographic overlay for ALL 33 Greater Harare
## districts (MAP-44..MAP-76), 48 Hero PBR Landmarks, 8 Enterable Public
## Buildings, NRZ Harare Railway Station, and RGM International Airport (114+
## clickable locations).
##
## Controls:
##   - Press Q              : Open the Harare Teleport Map (MOUSE_MODE_VISIBLE).
##   - Press Escape or Q    : Close the map immediately (restores mouse mode).
##   - Click pin / list row : Inspect location, badges, coordinates & distance.
##   - One-click Teleport   : Click "Teleport Here [Enter]" (or double-click pin
##                            / row) for ground-snapped fast travel.
##   - Mouse Wheel / Drag   : Zoom (0.65x .. 6.5x) & pan across Greater Harare.
## =============================================================================

class_name V4TeleportMap

signal map_opened
signal map_closed
signal landmark_selected(landmark_dict: Dictionary)
signal teleport_requested(landmark_dict: Dictionary)
signal teleported(landmark_dict: Dictionary, final_pos: Vector3)

@export var registry_path: String = ""
@export var start_open: bool = false
@export var restore_mouse_mode_on_close: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
@export var one_click_pin_teleport: bool = false

const DISTRICT_REGIONS: Array[String] = [
	"All",
	"CBD",
	"North",
	"West",
	"South/Mbare",
	"East",
	"Outer/Corridors",
]

const CATEGORY_COLORS: Dictionary = {
	"district": Color(0.96, 0.72, 0.25, 1.0),
	"landmark": Color(0.99, 0.85, 0.35, 1.0),
	"shopping": Color(0.39, 0.82, 0.72, 1.0),
	"transport": Color(0.92, 0.45, 0.36, 1.0),
	"civic": Color(0.55, 0.72, 0.98, 1.0),
	"sports": Color(0.58, 0.86, 0.46, 1.0),
	"culture": Color(0.84, 0.56, 0.92, 1.0),
	"industrial": Color(0.82, 0.62, 0.44, 1.0),
	"education": Color(0.48, 0.80, 0.94, 1.0),
	"medical": Color(0.96, 0.42, 0.52, 1.0),
}

const FILTER_CATEGORIES: Array[Dictionary] = [
	{"id": "all", "label": "All"},
	{"id": "enterable", "label": "[E] Enterable (8)"},
	{"id": "hero_pbr", "label": "Hero PBR (48)"},
	{"id": "district", "label": "Districts"},
	{"id": "landmark", "label": "Landmarks"},
	{"id": "shopping", "label": "Shopping"},
	{"id": "transport", "label": "Transport"},
	{"id": "civic", "label": "Civic"},
	{"id": "sports", "label": "Sports"},
	{"id": "culture", "label": "Culture"},
]

const REGISTRY_CANDIDATES: Array[String] = [
	"res://data/harare_full_landmarks_registry.json",
	"res://data/v4/harare_full_landmarks_registry.json",
	"res://harare_full_landmarks_registry.json",
	"res://scripts/v4/harare_full_landmarks_registry.json",
]

var _is_open: bool = false
var _registry: Dictionary = {}
var _landmarks: Array[Dictionary] = []
var _filtered_landmarks: Array[Dictionary] = []
var _district_zones: Array[Dictionary] = []
var _arterial_roads: Array[Dictionary] = []
var _rail_lines: Array[Dictionary] = []
var _world_bounds: Dictionary = {
	"min_x": -16500.0,
	"max_x": 18500.0,
	"min_z": -16500.0,
	"max_z": 22500.0,
}

var _selected_landmark: Dictionary = {}
var _active_region: String = "All"
var _active_category: String = "all"
var _active_district: String = "All 33 Districts"
var _search_query: String = ""

var _player_node: Node3D = null
var _world_root: Node = null
var _player_world_pos: Vector3 = Vector3.ZERO
var _last_distance_refresh_pos: Vector3 = Vector3(INF, INF, INF)
var _player_yaw_deg: float = 0.0
var _current_district_name: String = "Central Harare CBD Core"

# UI references
var _overlay_root: Control = null
var _player_status_label: Label = null
var _stats_label: Label = null
var _map_canvas: HarareFullMapCanvas = null
var _search_input: LineEdit = null
var _district_filter: OptionButton = null
var _region_buttons: Dictionary = {}
var _category_buttons: Dictionary = {}
var _landmark_list: ItemList = null
var _count_label: Label = null

# Info card references
var _info_card: PanelContainer = null
var _info_title: Label = null
var _info_badges: Label = null
var _info_meta: Label = null
var _info_desc: Label = null
var _info_coords: Label = null
var _teleport_button: Button = null


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("v4_map")
	add_to_group("v3_map")
	add_to_group("harare_map")
	add_to_group("map_overlay")

	_world_root = get_parent()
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
	if _player_node == null or not is_instance_valid(_player_node):
		_auto_discover_player()

	if _player_node != null and is_instance_valid(_player_node):
		_player_world_pos = _player_node.global_position
		_player_yaw_deg = rad_to_deg(_player_node.global_rotation.y)
		_current_district_name = resolve_district_name(_player_world_pos)

	if not _is_open:
		return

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


func bind_world(world_root: Node, player_node: Node3D = null) -> void:
	_world_root = world_root
	if player_node != null:
		set_player_node(player_node)


func set_player_node(node: Node3D) -> void:
	_player_node = node
	if _player_node != null and is_instance_valid(_player_node):
		set_player_world_position(_player_node.global_position, rad_to_deg(_player_node.global_rotation.y))


func set_player_world_position(pos: Vector3, yaw_deg: float = 0.0) -> void:
	_player_world_pos = pos
	_player_yaw_deg = yaw_deg
	_last_distance_refresh_pos = pos
	_current_district_name = resolve_district_name(pos)
	if _map_canvas != null:
		_map_canvas.player_world_pos = pos
		_map_canvas.player_yaw_deg = yaw_deg
		_map_canvas.queue_redraw()
	_update_player_status_label()
	_refresh_live_distances()


func get_current_district_name() -> String:
	return _current_district_name


func resolve_district_name(world_pos: Vector3) -> String:
	if _district_zones.is_empty():
		return _current_district_name
	var best_name: String = _current_district_name
	var best_score: float = INF
	for dz: Dictionary in _district_zones:
		var zp: Vector3 = _array_to_vec3(dz.get("world_pos", [0.0, 0.0, 0.0]))
		var dist: float = Vector2(world_pos.x - zp.x, world_pos.z - zp.z).length()
		var radius: float = maxf(400.0, float(dz.get("radius_m", 1500.0)))
		var norm_score: float = dist / radius
		if norm_score < best_score:
			best_score = norm_score
			best_name = str(dz.get("name", "Harare"))
	return best_name


func get_all_districts() -> Array[Dictionary]:
	return _district_zones.duplicate(true)


func get_all_landmarks() -> Array[Dictionary]:
	return _landmarks.duplicate(true)


func get_enterable_landmarks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for lm: Dictionary in _landmarks:
		if bool(lm.get("enterable", false)):
			out.append(lm)
	return out


func get_hero_pbr_landmarks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for lm: Dictionary in _landmarks:
		if bool(lm.get("is_hero_pbr", false)):
			out.append(lm)
	return out


func get_registry_stats() -> Dictionary:
	return {
		"districts": _district_zones.size(),
		"locations": _landmarks.size(),
		"hero_pbr": get_hero_pbr_landmarks().size(),
		"enterable": get_enterable_landmarks().size(),
		"filtered": _filtered_landmarks.size(),
	}


func set_region_filter(region_name: String) -> void:
	if region_name in DISTRICT_REGIONS:
		_on_region_clicked(region_name)


func set_category_filter(category_id: String) -> void:
	_on_category_clicked(category_id)


func set_search_query(query: String) -> void:
	_search_query = query.strip_edges()
	if _search_input != null and _search_input.text != _search_query:
		_search_input.text = _search_query
	_apply_filters()


func select_landmark_by_id(landmark_id: String) -> bool:
	for lm: Dictionary in _landmarks:
		if str(lm.get("id", "")) == landmark_id:
			_select_landmark(lm, true)
			return true
	return false


func teleport_to_landmark(id_or_query: String) -> bool:
	var needle: String = id_or_query.strip_edges().to_lower()
	if needle == "":
		return false
	for lm: Dictionary in _landmarks:
		if str(lm.get("id", "")).to_lower() == needle:
			_select_landmark(lm, false)
			teleport_to_selected()
			return true
	for lm: Dictionary in _landmarks:
		var hay: String = (
			str(lm.get("name", "")) + " " + str(lm.get("district", "")) + " " + str(lm.get("map_task", ""))
		).to_lower()
		if hay.contains(needle):
			_select_landmark(lm, false)
			teleport_to_selected()
			return true
	return false


func teleport_to_selected() -> void:
	if _selected_landmark.is_empty():
		return
	var lm: Dictionary = _selected_landmark.duplicate(true)
	var raw_spawn: Vector3 = _array_to_vec3(
		lm.get("safe_spawn_pos", lm.get("world_pos", [0.0, 0.5, 0.0]))
	)
	var snapped_pos: Vector3 = _snap_position_to_ground(raw_spawn)
	lm["resolved_spawn_pos"] = [snapped_pos.x, snapped_pos.y, snapped_pos.z]

	# Notify listeners first so world streamer can load target district cells
	teleport_requested.emit(lm)
	if _world_root != null and is_instance_valid(_world_root):
		if _world_root.has_method("prepare_district_at"):
			_world_root.call("prepare_district_at", snapped_pos)
		elif _world_root.has_method("stream_district_at"):
			_world_root.call("stream_district_at", snapped_pos)

	# Perform ground-snapped player teleportation directly if player node is known
	if _player_node == null or not is_instance_valid(_player_node):
		_auto_discover_player()
	if _player_node != null and is_instance_valid(_player_node):
		if _player_node.has_method("teleport_to"):
			_player_node.call("teleport_to", snapped_pos)
		else:
			_player_node.global_position = snapped_pos
			if _player_node is CharacterBody3D:
				(_player_node as CharacterBody3D).velocity = Vector3.ZERO
		_player_world_pos = snapped_pos

	_current_district_name = str(lm.get("district", resolve_district_name(snapped_pos)))
	_notify_hud_after_teleport(lm)
	teleported.emit(lm, snapped_pos)
	close_map()


# =============================================================================
# Ground-Snapping & HUD Integration
# =============================================================================

func _snap_position_to_ground(target: Vector3) -> Vector3:
	var best_y: float = target.y
	var found_ground: bool = false

	# 1. Ask world terrain height helper if present
	var world_node: Node = _world_root if (_world_root != null and is_instance_valid(_world_root)) else get_tree().current_scene
	if world_node != null and world_node.has_method("get_ground_height"):
		var h: float = float(world_node.call("get_ground_height", target.x, target.z))
		if is_finite(h):
			best_y = h + 0.18
			found_ground = true

	# 2. Physics 3D raycast from sky down to terrain/road surface (collision mask 1)
	if _player_node != null and is_instance_valid(_player_node):
		var w3d: World3D = _player_node.get_world_3d()
		if w3d != null and w3d.direct_space_state != null:
			var from_pt: Vector3 = Vector3(target.x, maxf(best_y + 120.0, 180.0), target.z)
			var to_pt: Vector3 = Vector3(target.x, -60.0, target.z)
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from_pt, to_pt, 1)
			query.collide_with_areas = false
			query.collide_with_bodies = true
			if _player_node is CollisionObject3D:
				query.exclude = [(_player_node as CollisionObject3D).get_rid()]
			var hit: Dictionary = w3d.direct_space_state.intersect_ray(query)
			if not hit.is_empty():
				var hit_pos: Vector3 = hit.get("position", target)
				if is_finite(hit_pos.y):
					best_y = maxf(best_y, hit_pos.y + 0.18) if found_ground else (hit_pos.y + 0.18)
					found_ground = true

	if not found_ground:
		best_y = maxf(0.25, target.y)
	return Vector3(target.x, best_y, target.z)


func _notify_hud_after_teleport(lm: Dictionary) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var hud: Node = tree.get_first_node_in_group("v4_hud")
	if hud == null:
		hud = tree.get_first_node_in_group("hud")
	if hud == null or not is_instance_valid(hud):
		return
	var dist_name: String = str(lm.get("district", ""))
	var lm_name: String = str(lm.get("name", ""))
	if hud.has_method("set_district_name"):
		hud.call("set_district_name", dist_name, lm_name)
	if hud.has_method("show_toast"):
		var suffix: String = "  [E] Enterable" if bool(lm.get("enterable", false)) else ""
		hud.call("show_toast", "Fast-traveled to %s (%s)%s" % [lm_name, dist_name, suffix], 2.8)


func _auto_discover_player() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for grp in ["v4_player", "v3_player", "player", "players"]:
		var found: Node = tree.get_first_node_in_group(grp)
		if found is Node3D:
			_player_node = found as Node3D
			return


# =============================================================================
# Registry Loading
# =============================================================================

func _load_registry_auto() -> void:
	var candidates: Array[String] = []
	if registry_path.strip_edges() != "":
		candidates.append(registry_path.strip_edges())
	var script_res: Resource = get_script()
	if script_res != null and script_res.resource_path != "":
		var sibling: String = script_res.resource_path.get_base_dir().path_join("harare_full_landmarks_registry.json")
		candidates.append(sibling)
	for c: String in REGISTRY_CANDIDATES:
		if not (c in candidates):
			candidates.append(c)

	for path: String in candidates:
		if FileAccess.file_exists(path):
			if _load_registry_from_path(path):
				return

	push_warning("V4TeleportMap: Could not locate harare_full_landmarks_registry.json; using minimal CBD fallback.")
	_landmarks = [{
		"id": "cbd_origin",
		"name": "Central Harare CBD (Samora x Julius Nyerere)",
		"district": "Central Harare CBD Core",
		"region": "CBD",
		"category": "district",
		"map_task": "MAP-45",
		"description": "World origin (0,0,0) at Samora Machel Ave x Julius Nyerere Way.",
		"world_pos": [0.0, 0.5, 0.0],
		"safe_spawn_pos": [6.0, 0.5, 6.0],
		"map_uv": [0.47, 0.42],
		"is_hero_pbr": false,
		"enterable": false,
	}]


func _load_registry_from_path(path: String) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var raw_text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_error("V4TeleportMap: Invalid JSON in %s" % path)
		return false

	_registry = parsed as Dictionary
	if _registry.has("world_bounds") and _registry["world_bounds"] is Dictionary:
		_world_bounds = _registry["world_bounds"]

	_district_zones.clear()
	for dz in _registry.get("district_zones", []):
		if dz is Dictionary:
			_district_zones.append(dz)

	_arterial_roads.clear()
	for ar in _registry.get("arterial_roads", []):
		if ar is Dictionary:
			_arterial_roads.append(ar)

	_rail_lines.clear()
	for rl in _registry.get("rail_lines", []):
		if rl is Dictionary:
			_rail_lines.append(rl)

	_landmarks.clear()
	for lm in _registry.get("landmarks", []):
		if lm is Dictionary:
			_landmarks.append(lm)

	return not _landmarks.is_empty()


# =============================================================================
# UI Binding & Styling
# =============================================================================

func _bind_or_build_ui() -> void:
	_overlay_root = get_node_or_null("OverlayRoot") as Control
	if _overlay_root == null:
		_build_fallback_ui_tree()

	var hdr_path: String = "OverlayRoot/Margin/MainVBox/HeaderPanel/HeaderHBox"
	_player_status_label = get_node_or_null(hdr_path + "/PlayerStatusLabel") as Label
	_stats_label = get_node_or_null(hdr_path + "/StatsLabel") as Label

	var zoom_out: Button = get_node_or_null(hdr_path + "/ZoomOutButton") as Button
	var zoom_in: Button = get_node_or_null(hdr_path + "/ZoomInButton") as Button
	var focus_cbd: Button = get_node_or_null(hdr_path + "/FocusCbdButton") as Button
	var reset_btn: Button = get_node_or_null(hdr_path + "/ResetViewButton") as Button
	var close_btn: Button = get_node_or_null(hdr_path + "/CloseButton") as Button
	if zoom_out:
		zoom_out.pressed.connect(func() -> void: _zoom_map(0.78))
	if zoom_in:
		zoom_in.pressed.connect(func() -> void: _zoom_map(1.28))
	if focus_cbd:
		focus_cbd.pressed.connect(_focus_on_cbd)
	if reset_btn:
		reset_btn.pressed.connect(_reset_map_view)
	if close_btn:
		close_btn.pressed.connect(close_map)

	var map_host: Control = get_node_or_null("OverlayRoot/Margin/MainVBox/BodyHBox/MapPanel/MapCanvasHost") as Control
	if map_host != null:
		_map_canvas = HarareFullMapCanvas.new()
		_map_canvas.name = "HarareFullMapCanvas"
		_map_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_map_canvas.world_bounds = _world_bounds
		_map_canvas.district_zones = _district_zones
		_map_canvas.arterial_roads = _arterial_roads
		_map_canvas.rail_lines = _rail_lines
		_map_canvas.category_colors = CATEGORY_COLORS
		_map_canvas.pin_clicked.connect(_on_canvas_pin_clicked)
		_map_canvas.pin_double_clicked.connect(_on_canvas_pin_double_clicked)
		map_host.add_child(_map_canvas)
		map_host.move_child(_map_canvas, 0)

	var info_base: String = "OverlayRoot/Margin/MainVBox/BodyHBox/MapPanel/MapCanvasHost/InfoCard"
	_info_card = get_node_or_null(info_base) as PanelContainer
	_info_title = get_node_or_null(info_base + "/InfoVBox/InfoTitle") as Label
	_info_badges = get_node_or_null(info_base + "/InfoVBox/InfoBadges") as Label
	_info_meta = get_node_or_null(info_base + "/InfoVBox/InfoMeta") as Label
	_info_desc = get_node_or_null(info_base + "/InfoVBox/InfoDesc") as Label
	_info_coords = get_node_or_null(info_base + "/InfoVBox/InfoCoords") as Label
	_teleport_button = get_node_or_null(info_base + "/InfoVBox/TeleportButton") as Button
	if _teleport_button:
		_teleport_button.pressed.connect(teleport_to_selected)

	var sb_base: String = "OverlayRoot/Margin/MainVBox/BodyHBox/SidebarPanel/SidebarVBox"
	_search_input = get_node_or_null(sb_base + "/SearchInput") as LineEdit
	_district_filter = get_node_or_null(sb_base + "/DistrictFilter") as OptionButton
	_count_label = get_node_or_null(sb_base + "/CountLabel") as Label
	_landmark_list = get_node_or_null(sb_base + "/LandmarkList") as ItemList

	if _search_input:
		_search_input.text_changed.connect(_on_search_changed)
	if _district_filter:
		_district_filter.item_selected.connect(_on_district_selected)
	if _landmark_list:
		_landmark_list.item_selected.connect(_on_list_item_selected)
		_landmark_list.item_activated.connect(_on_list_item_activated)

	var region_flow: Container = get_node_or_null(sb_base + "/DistrictFilterFlow") as Container
	if region_flow != null:
		for child in region_flow.get_children():
			child.queue_free()
		_region_buttons.clear()
		for r: String in DISTRICT_REGIONS:
			var btn: Button = Button.new()
			btn.text = r
			btn.toggle_mode = true
			btn.button_pressed = (r == _active_region)
			btn.add_theme_font_size_override("font_size", 11)
			btn.pressed.connect(_on_region_clicked.bind(r))
			region_flow.add_child(btn)
			_region_buttons[r] = btn

	var cat_flow: Container = get_node_or_null(sb_base + "/CategoryFlow") as Container
	if cat_flow != null:
		for child in cat_flow.get_children():
			child.queue_free()
		_category_buttons.clear()
		for c_def: Dictionary in FILTER_CATEGORIES:
			var cid: String = str(c_def["id"])
			var btn: Button = Button.new()
			btn.text = str(c_def["label"])
			btn.toggle_mode = true
			btn.button_pressed = (cid == _active_category)
			btn.add_theme_font_size_override("font_size", 11)
			btn.pressed.connect(_on_category_clicked.bind(cid))
			cat_flow.add_child(btn)
			_category_buttons[cid] = btn

	if _stats_label != null:
		var st: Dictionary = get_registry_stats()
		_stats_label.text = "%d Districts · %d Hero PBR · %d Enterable · %d POIs" % [
			int(st["districts"]), int(st["hero_pbr"]), int(st["enterable"]), int(st["locations"])
		]


func _build_fallback_ui_tree() -> void:
	_overlay_root = Control.new()
	_overlay_root.name = "OverlayRoot"
	_overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay_root)


func _populate_district_dropdown() -> void:
	if _district_filter == null:
		return
	_district_filter.clear()
	_district_filter.add_item("All 33 Districts")
	var sorted_zones: Array[Dictionary] = _district_zones.duplicate()
	sorted_zones.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("name", "")) < str(b.get("name", ""))
	)
	for dz: Dictionary in sorted_zones:
		var dname: String = str(dz.get("name", ""))
		var label: String = ("%s [NEW]" % dname) if bool(dz.get("is_new_v4", false)) else dname
		_district_filter.add_item(label)
		_district_filter.set_item_metadata(_district_filter.item_count - 1, dname)


# =============================================================================
# Filtering & Selection
# =============================================================================

func _apply_filters() -> void:
	_filtered_landmarks.clear()
	var q: String = _search_query.to_lower()
	for lm: Dictionary in _landmarks:
		if _active_region != "All" and str(lm.get("region", "")) != _active_region:
			continue
		if _active_district != "All 33 Districts" and str(lm.get("district", "")) != _active_district:
			continue
		if _active_category == "enterable":
			if not bool(lm.get("enterable", false)):
				continue
		elif _active_category == "hero_pbr":
			if not bool(lm.get("is_hero_pbr", false)):
				continue
		elif _active_category != "all":
			if str(lm.get("category", "")) != _active_category:
				continue
		if q != "":
			var hay: String = (
				str(lm.get("name", "")) + " "
				+ str(lm.get("district", "")) + " "
				+ str(lm.get("region", "")) + " "
				+ str(lm.get("category", "")) + " "
				+ str(lm.get("map_task", "")) + " "
				+ str(lm.get("description", "")) + " "
				+ ("enterable interior" if bool(lm.get("enterable", false)) else "") + " "
				+ ("hero pbr" if bool(lm.get("is_hero_pbr", false)) else "")
			).to_lower()
			if not hay.contains(q):
				continue
		_filtered_landmarks.append(lm)

	_rebuild_sidebar_list()
	if _map_canvas != null:
		_map_canvas.visible_landmarks = _filtered_landmarks
		_map_canvas.queue_redraw()
	if _count_label != null:
		_count_label.text = "Showing %d / %d Harare locations (%d districts)" % [
			_filtered_landmarks.size(), _landmarks.size(), _district_zones.size()
		]


func _rebuild_sidebar_list() -> void:
	if _landmark_list == null:
		return
	_landmark_list.clear()
	var selected_id: String = str(_selected_landmark.get("id", ""))
	for i: int in _filtered_landmarks.size():
		var lm: Dictionary = _filtered_landmarks[i]
		var prefix: String = ""
		if bool(lm.get("enterable", false)):
			prefix += "[E] "
		if bool(lm.get("is_hero_pbr", false)):
			prefix += "★ "
		var dist_m: float = _distance_to_landmark(lm)
		var dist_str: String = ("%.1f km" % (dist_m / 1000.0)) if dist_m >= 1000.0 else ("%d m" % int(round(dist_m)))
		var row_text: String = "%s%s  ·  %s (%s)" % [prefix, str(lm.get("name", "")), str(lm.get("district", "")), dist_str]
		_landmark_list.add_item(row_text)
		var cat: String = str(lm.get("category", "landmark"))
		var col: Color = CATEGORY_COLORS.get(cat, Color.WHITE)
		if bool(lm.get("enterable", false)):
			col = Color(0.32, 0.94, 0.68, 1.0)
		_landmark_list.set_item_custom_fg_color(i, col)
		if str(lm.get("id", "")) == selected_id:
			_landmark_list.select(i)


func _select_landmark(lm: Dictionary, pan_to_it: bool) -> void:
	_selected_landmark = lm
	_update_info_card()
	if _map_canvas != null:
		_map_canvas.selected_id = str(lm.get("id", ""))
		if pan_to_it:
			_map_canvas.focus_world_pos(_array_to_vec3(lm.get("world_pos", [0.0, 0.0, 0.0])))
		_map_canvas.queue_redraw()
	landmark_selected.emit(lm)


func _update_info_card() -> void:
	if _selected_landmark.is_empty():
		return
	var lm: Dictionary = _selected_landmark
	if _info_title:
		_info_title.text = str(lm.get("name", "Harare Location"))
	if _info_badges:
		var badges: PackedStringArray = PackedStringArray()
		if bool(lm.get("enterable", false)):
			badges.append("[E] ENTERABLE PUBLIC BUILDING")
		if bool(lm.get("is_hero_pbr", false)):
			badges.append("★ HERO PBR LANDMARK")
		var mtask: String = str(lm.get("map_task", ""))
		if mtask != "":
			badges.append(mtask)
		_info_badges.text = "  ·  ".join(badges)
		_info_badges.visible = not badges.is_empty()
		if bool(lm.get("enterable", false)):
			_info_badges.add_theme_color_override("font_color", Color(0.32, 0.94, 0.68, 1.0))
		else:
			_info_badges.add_theme_color_override("font_color", Color(0.98, 0.80, 0.30, 1.0))
	if _info_meta:
		var dist_m: float = _distance_to_landmark(lm)
		var dist_str: String = ("%.1f km" % (dist_m / 1000.0)) if dist_m >= 1000.0 else ("%d m" % int(round(dist_m)))
		_info_meta.text = "%s (%s) · %s · %s away" % [
			str(lm.get("district", "")),
			str(lm.get("region", "")),
			str(lm.get("category", "")).to_upper(),
			dist_str,
		]
	if _info_desc:
		_info_desc.text = str(lm.get("description", ""))
	if _info_coords:
		var sp: Vector3 = _array_to_vec3(lm.get("safe_spawn_pos", lm.get("world_pos", [0.0, 0.5, 0.0])))
		_info_coords.text = "Ground-Snapped Spawn: X %.0fm, Z %.0fm  (%.4f°, %.4f°)" % [
			sp.x, sp.z, float(lm.get("lat", -17.8292)), float(lm.get("lon", 31.0522))
		]


func _update_player_status_label() -> void:
	if _player_status_label == null:
		return
	_player_status_label.text = "Player: %s (X %.0fm, Z %.0fm)" % [
		_current_district_name, _player_world_pos.x, _player_world_pos.z
	]


func _refresh_live_distances() -> void:
	_update_info_card()
	_rebuild_sidebar_list()


func _distance_to_landmark(lm: Dictionary) -> float:
	var wp: Vector3 = _array_to_vec3(lm.get("world_pos", [0.0, 0.0, 0.0]))
	return Vector2(wp.x - _player_world_pos.x, wp.z - _player_world_pos.z).length()


func _set_overlay_visible(vis: bool) -> void:
	visible = vis
	if _overlay_root != null:
		_overlay_root.visible = vis


# =============================================================================
# Signal Callbacks
# =============================================================================

func _on_region_clicked(region_name: String) -> void:
	_active_region = region_name
	for r: String in _region_buttons.keys():
		var b: Button = _region_buttons[r]
		if b != null:
			b.button_pressed = (r == region_name)
	_apply_filters()


func _on_category_clicked(category_id: String) -> void:
	_active_category = category_id
	for cid: String in _category_buttons.keys():
		var b: Button = _category_buttons[cid]
		if b != null:
			b.button_pressed = (cid == category_id)
	_apply_filters()


func _on_search_changed(new_text: String) -> void:
	_search_query = new_text.strip_edges()
	_apply_filters()


func _on_district_selected(idx: int) -> void:
	if _district_filter == null:
		return
	if idx <= 0:
		_active_district = "All 33 Districts"
	else:
		var meta: Variant = _district_filter.get_item_metadata(idx)
		_active_district = str(meta) if meta != null else _district_filter.get_item_text(idx)
	_apply_filters()
	if not _filtered_landmarks.is_empty():
		_select_landmark(_filtered_landmarks[0], true)


func _on_list_item_selected(idx: int) -> void:
	if idx >= 0 and idx < _filtered_landmarks.size():
		_select_landmark(_filtered_landmarks[idx], true)


func _on_list_item_activated(idx: int) -> void:
	if idx >= 0 and idx < _filtered_landmarks.size():
		_select_landmark(_filtered_landmarks[idx], false)
		teleport_to_selected()


func _on_canvas_pin_clicked(lm: Dictionary) -> void:
	var already_selected: bool = str(_selected_landmark.get("id", "")) == str(lm.get("id", ""))
	_select_landmark(lm, false)
	if one_click_pin_teleport or already_selected:
		teleport_to_selected()


func _on_canvas_pin_double_clicked(lm: Dictionary) -> void:
	_select_landmark(lm, false)
	teleport_to_selected()


func _zoom_map(factor: float) -> void:
	if _map_canvas != null:
		_map_canvas.set_zoom(_map_canvas.zoom_level * factor)


func _focus_on_cbd() -> void:
	if _map_canvas != null:
		_map_canvas.set_zoom(3.2)
		_map_canvas.focus_world_pos(Vector3.ZERO)


func _reset_map_view() -> void:
	if _map_canvas != null:
		_map_canvas.reset_view()


static func _array_to_vec3(arr: Variant) -> Vector3:
	if arr is Vector3:
		return arr as Vector3
	if arr is Array and (arr as Array).size() >= 3:
		var a: Array = arr as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO


# =============================================================================
# Inner Cartographic Canvas (33 Districts + Arterials + NRZ Rail + 114 Pins)
# =============================================================================

class HarareFullMapCanvas extends Control:
	signal pin_clicked(landmark: Dictionary)
	signal pin_double_clicked(landmark: Dictionary)

	var world_bounds: Dictionary = {"min_x": -16500.0, "max_x": 18500.0, "min_z": -16500.0, "max_z": 22500.0}
	var district_zones: Array[Dictionary] = []
	var arterial_roads: Array[Dictionary] = []
	var rail_lines: Array[Dictionary] = []
	var visible_landmarks: Array[Dictionary] = []
	var category_colors: Dictionary = {}
	var selected_id: String = ""
	var player_world_pos: Vector3 = Vector3.ZERO
	var player_yaw_deg: float = 0.0

	var zoom_level: float = 1.0
	var pan_offset: Vector2 = Vector2.ZERO
	var _dragging: bool = false
	var _drag_moved: bool = false
	var _last_mouse: Vector2 = Vector2.ZERO
	var _pulse_time: float = 0.0
	var _hovered_id: String = ""


	func advance_animation(delta: float) -> void:
		_pulse_time += delta
		queue_redraw()


	func set_zoom(new_zoom: float) -> void:
		zoom_level = clampf(new_zoom, 0.65, 6.5)
		queue_redraw()


	func reset_view() -> void:
		zoom_level = 1.0
		pan_offset = Vector2.ZERO
		queue_redraw()


	func focus_world_pos(wpos: Vector3) -> void:
		var base_pt: Vector2 = _world_to_base(wpos)
		pan_offset = (size * 0.5 - base_pt) * zoom_level
		queue_redraw()


	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				set_zoom(zoom_level * 1.18)
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				set_zoom(zoom_level * 0.85)
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_dragging = true
					_drag_moved = false
					_last_mouse = mb.position
					if mb.double_click:
						var hit_dc: Dictionary = _hit_test_pin(mb.position)
						if not hit_dc.is_empty():
							pin_double_clicked.emit(hit_dc)
							_dragging = false
				else:
					_dragging = false
					if not _drag_moved:
						var hit: Dictionary = _hit_test_pin(mb.position)
						if not hit.is_empty():
							pin_clicked.emit(hit)
		elif event is InputEventMouseMotion:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			if _dragging:
				var delta_m: Vector2 = mm.position - _last_mouse
				if delta_m.length() > 2.5:
					_drag_moved = true
				pan_offset += delta_m
				_last_mouse = mm.position
				queue_redraw()
			else:
				var hit_h: Dictionary = _hit_test_pin(mm.position)
				var new_hid: String = str(hit_h.get("id", ""))
				if new_hid != _hovered_id:
					_hovered_id = new_hid
					queue_redraw()


	func _draw() -> void:
		var rect: Rect2 = Rect2(Vector2.ZERO, size)
		draw_rect(rect, Color(0.045, 0.062, 0.088, 1.0), true)

		# Subtle grid
		var grid_col: Color = Color(0.18, 0.25, 0.34, 0.22)
		var step: float = 64.0 * clampf(zoom_level, 0.75, 2.5)
		var gx: float = fposmod(pan_offset.x, step)
		while gx < size.x:
			draw_line(Vector2(gx, 0.0), Vector2(gx, size.y), grid_col, 1.0)
			gx += step
		var gy: float = fposmod(pan_offset.y, step)
		while gy < size.y:
			draw_line(Vector2(0.0, gy), Vector2(size.x, gy), grid_col, 1.0)
			gy += step

		var font: Font = ThemeDB.fallback_font

		# 1. All 33 District Zones
		for dz: Dictionary in district_zones:
			var wp: Vector3 = V4TeleportMap._array_to_vec3(dz.get("world_pos", [0.0, 0.0, 0.0]))
			var center: Vector2 = _world_to_screen(wp)
			var rad_px: float = _meters_to_pixels(float(dz.get("radius_m", 1400.0)))
			var col: Color = Color.from_string(str(dz.get("color", "#F5B841")), Color(0.95, 0.72, 0.25))
			draw_circle(center, rad_px, Color(col.r, col.g, col.b, 0.09))
			draw_arc(center, rad_px, 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.34), 1.2, true)
			if zoom_level >= 0.85 and font != null:
				var dlabel: String = str(dz.get("name", ""))
				draw_string(font, center + Vector2(-42.0, 4.0), dlabel, HORIZONTAL_ALIGNMENT_LEFT, 140.0, 10, Color(col.r, col.g, col.b, 0.65))

		# 2. Arterial Roads
		for ar: Dictionary in arterial_roads:
			var pts: PackedVector2Array = _world_poly_to_screen(ar.get("world_points", []))
			if pts.size() >= 2:
				var rcol: Color = Color.from_string(str(ar.get("color", "#F5B841")), Color(0.95, 0.72, 0.25))
				draw_polyline(pts, Color(rcol.r, rcol.g, rcol.b, 0.58), clampf(float(ar.get("width", 2.4)) * 0.75, 1.2, 3.2), true)

		# 3. NRZ Rail Lines
		for rl: Dictionary in rail_lines:
			var rpts: PackedVector2Array = _world_poly_to_screen(rl.get("world_points", []))
			if rpts.size() >= 2:
				draw_polyline(rpts, Color(0.78, 0.84, 0.92, 0.45), 1.6, true)

		# 4. Pins (114+ clickable locations)
		for lm: Dictionary in visible_landmarks:
			var wp: Vector3 = V4TeleportMap._array_to_vec3(lm.get("world_pos", [0.0, 0.0, 0.0]))
			var pt: Vector2 = _world_to_screen(wp)
			if not rect.grow(24.0).has_point(pt):
				continue
			var lid: String = str(lm.get("id", ""))
			var is_sel: bool = (lid == selected_id)
			var is_hov: bool = (lid == _hovered_id)
			var is_enter: bool = bool(lm.get("enterable", false))
			var is_hero: bool = bool(lm.get("is_hero_pbr", false))
			var cat: String = str(lm.get("category", "landmark"))
			var col: Color = category_colors.get(cat, Color.WHITE)
			var pin_r: float = 5.5 if (is_sel or is_hov) else (4.6 if (is_enter or is_hero) else 3.6)

			if is_enter:
				# Distinct emerald diamond halo for the 8 Enterable Public Buildings
				var d: float = pin_r + 4.5
				var diamond: PackedVector2Array = PackedVector2Array([
					pt + Vector2(0, -d), pt + Vector2(d, 0), pt + Vector2(0, d), pt + Vector2(-d, 0), pt + Vector2(0, -d)
				])
				draw_polyline(diamond, Color(0.24, 0.96, 0.68, 0.95), 2.0, true)
			elif is_hero:
				draw_arc(pt, pin_r + 2.5, 0.0, TAU, 16, Color(0.99, 0.82, 0.28, 0.72), 1.3, true)

			draw_circle(pt, pin_r, col)
			draw_arc(pt, pin_r, 0.0, TAU, 16, Color(0.05, 0.07, 0.1, 0.9), 1.2, true)

			if is_sel:
				var pulse_r: float = pin_r + 5.0 + sin(_pulse_time * 5.0) * 2.5
				draw_arc(pt, pulse_r, 0.0, TAU, 24, Color(1.0, 0.96, 0.82, 0.95), 2.0, true)

			if (is_sel or is_hov or (zoom_level >= 2.2 and (is_enter or is_hero))) and font != null:
				var tag: String = ("[E] " if is_enter else "") + str(lm.get("name", ""))
				draw_string(font, pt + Vector2(8.0, -4.0), tag, HORIZONTAL_ALIGNMENT_LEFT, 220.0, 11, Color(0.98, 0.98, 1.0, 0.95))

		# 5. Player Position Marker
		var p_pt: Vector2 = _world_to_screen(player_world_pos)
		draw_circle(p_pt, 6.0, Color(0.22, 0.88, 1.0, 0.95))
		draw_arc(p_pt, 10.0 + sin(_pulse_time * 4.0) * 2.0, 0.0, TAU, 20, Color(0.22, 0.88, 1.0, 0.65), 1.6, true)

		# 6. Compass Rose (Top-Left of canvas)
		if font != null:
			var cpos: Vector2 = Vector2(34.0, 34.0)
			draw_circle(cpos, 18.0, Color(0.06, 0.09, 0.14, 0.85))
			draw_arc(cpos, 18.0, 0.0, TAU, 24, Color(0.95, 0.74, 0.26, 0.7), 1.4, true)
			draw_string(font, cpos + Vector2(-4.0, -6.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.98, 0.82, 0.34, 1.0))


	func _hit_test_pin(mouse_pos: Vector2) -> Dictionary:
		var best: Dictionary = {}
		var best_dist: float = 15.0
		for lm: Dictionary in visible_landmarks:
			var wp: Vector3 = V4TeleportMap._array_to_vec3(lm.get("world_pos", [0.0, 0.0, 0.0]))
			var d: float = mouse_pos.distance_to(_world_to_screen(wp))
			if d < best_dist:
				best_dist = d
				best = lm
		return best


	func _world_to_base(wpos: Vector3) -> Vector2:
		var min_x: float = float(world_bounds.get("min_x", -16500.0))
		var max_x: float = float(world_bounds.get("max_x", 18500.0))
		var min_z: float = float(world_bounds.get("min_z", -16500.0))
		var max_z: float = float(world_bounds.get("max_z", 22500.0))
		var u: float = (wpos.x - min_x) / maxf(1.0, max_x - min_x)
		var v: float = (wpos.z - min_z) / maxf(1.0, max_z - min_z)
		var pad: float = 28.0
		var usable_w: float = maxf(10.0, size.x - pad * 2.0)
		var usable_h: float = maxf(10.0, size.y - pad * 2.0)
		return Vector2(pad + u * usable_w, pad + v * usable_h)


	func _world_to_screen(wpos: Vector3) -> Vector2:
		var base: Vector2 = _world_to_base(wpos)
		var mid: Vector2 = size * 0.5
		return mid + (base - mid) * zoom_level + pan_offset


	func _meters_to_pixels(meters: float) -> float:
		var span_x: float = maxf(1.0, float(world_bounds.get("max_x", 18500.0)) - float(world_bounds.get("min_x", -16500.0)))
		return clampf((meters / span_x) * maxf(100.0, size.x - 56.0) * zoom_level, 8.0, 260.0)


	func _world_poly_to_screen(raw_pts: Variant) -> PackedVector2Array:
		var out: PackedVector2Array = PackedVector2Array()
		if raw_pts is Array:
			for p in (raw_pts as Array):
				out.append(_world_to_screen(V4TeleportMap._array_to_vec3(p)))
		return out
