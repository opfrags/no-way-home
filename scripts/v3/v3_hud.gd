extends CanvasLayer
class_name V3HUD
## =============================================================================
## No Way Home (V3 — Phase 2) — Sleek Top-Left & Bottom-Bar HUD
## -----------------------------------------------------------------------------
## Displays:
##   - Top-left card: Current Harare district / landmark name, active character
##     name, color-coded 6-state locomotion badge (Idle / Walk / Run / Slide /
##     Crouch / Jump), live speed readout (m/s), compass heading, time-of-day
##     preset, and live FPS counter.
##   - Top-center toast: Brief transient feedback on fast-travel, character
##     switch, or time-of-day preset change.
##   - Bottom-center bar: Clean, unobtrusive control hints including Slide/Crouch.
##
## Integration:
##   - Works out-of-the-box by auto-discovering the active player, camera,
##     V3HarareLighting / HarareDayNightCycle, and V3TeleportMap.
##   - Also exposes explicit setter APIs (`set_district_name`, `set_locomotion_state`,
##     `set_speed_mps`, `set_character_name`, `set_time_preset`,
##     `set_compass_degrees`, `set_map_open`, `show_toast`).
## =============================================================================

const CONTROL_HINTS_PLAYING: String = (
	"WASD Move | Shift Run | C/Ctrl Slide·Crouch | Space Jump | Q Harare Map | Esc Close Map | T Time | Tab Character"
)
const CONTROL_HINTS_MAP_OPEN: String = (
	"Click Landmark to Teleport | Esc Close Map | Q Toggle Map"
)

## Fallback Harare landmarks (world coordinates in metres, +X = East, -Z = North,
## aligned with HarareGeo origin at Central Harare CBD -17.8292, 31.0522).
const FALLBACK_LANDMARKS: Array[Dictionary] = [
	{"name": "Harare CBD — First Street", "district": "Central Harare", "pos": Vector3(0.0, 0.0, 0.0)},
	{"name": "Eastgate Centre", "district": "Central Harare", "pos": Vector3(540.0, 0.0, 290.0)},
	{"name": "Mbare Musika", "district": "Mbare", "pos": Vector3(-1560.0, 0.0, 3310.0)},
	{"name": "Highlands Park", "district": "Highlands", "pos": Vector3(4010.0, 0.0, -3350.0)},
	{"name": "Westgate Mall", "district": "Westgate", "pos": Vector3(-8290.0, 0.0, -7010.0)},
	{"name": "Sam Levy's Village", "district": "Borrowdale", "pos": Vector3(4060.0, 0.0, -7730.0)},
	{"name": "Avondale Shopping Centre", "district": "Avondale", "pos": Vector3(-975.0, 0.0, -4020.0)},
	{"name": "Ridgeway North", "district": "Ridgeway", "pos": Vector3(5720.0, 0.0, -3330.0)},
]

const STATE_COLORS: Dictionary = {
	"Idle": Color(0.58, 0.64, 0.72, 1.0),
	"Walk": Color(0.28, 0.80, 0.56, 1.0),
	"Run": Color(0.95, 0.72, 0.24, 1.0),
	"Slide": Color(0.96, 0.44, 0.24, 1.0),
	"Crouch": Color(0.66, 0.54, 0.96, 1.0),
	"Jump": Color(0.36, 0.74, 0.98, 1.0),
}

@export_group("Optional Explicit References")
@export var world_root_path: NodePath
@export var player_path: NodePath
@export var environment_path: NodePath
@export var map_overlay_path: NodePath

@export_group("Behavior")
@export var auto_poll_scene: bool = true
@export var walk_speed_threshold: float = 0.35
@export var run_speed_threshold: float = 4.8

@onready var _district_label: Label = $SafeMargin/TopLeftCard/CardPad/CardRow/InfoCol/DistrictLabel
@onready var _character_label: Label = $SafeMargin/TopLeftCard/CardPad/CardRow/InfoCol/IdentityRow/CharacterLabel
@onready var _state_badge: PanelContainer = $SafeMargin/TopLeftCard/CardPad/CardRow/InfoCol/IdentityRow/StateBadge
@onready var _state_label: Label = $SafeMargin/TopLeftCard/CardPad/CardRow/InfoCol/IdentityRow/StateBadge/StatePad/StateLabel
@onready var _speed_label: Label = $SafeMargin/TopLeftCard/CardPad/CardRow/InfoCol/IdentityRow/SpeedLabel
@onready var _compass_label: Label = $SafeMargin/TopLeftCard/CardPad/CardRow/InfoCol/MetaRow/CompassLabel
@onready var _time_label: Label = $SafeMargin/TopLeftCard/CardPad/CardRow/InfoCol/MetaRow/TimeLabel
@onready var _fps_label: Label = $SafeMargin/TopLeftCard/CardPad/CardRow/InfoCol/MetaRow/FpsLabel
@onready var _hints_label: Label = $SafeMargin/BottomBarWrap/BottomBar/BarPad/HintsLabel
@onready var _toast_panel: PanelContainer = $SafeMargin/ToastWrap/ToastPanel
@onready var _toast_label: Label = $SafeMargin/ToastWrap/ToastPanel/ToastPad/ToastLabel

var _world_root: Node = null
var _player_ref: Node = null
var _env_ref: Node = null
var _map_ref: Node = null

var _district_override: String = ""
var _character_override: String = ""
var _state_override: String = ""
var _time_override: String = ""
var _speed_override: float = -1.0
var _is_map_open: bool = false
var _toast_timer: float = 0.0
var _discover_cooldown: float = 0.0
var _fps_cooldown: float = 0.0
var _badge_style: StyleBoxFlat = null

var current_district_name: String = "Harare CBD — First Street"
var current_character_name: String = "Munashe"
var current_locomotion_state: String = "Idle"
var current_speed_mps: float = 0.0
var current_time_preset: String = "Golden Hour"
var current_compass_heading: String = "N · 000°"
var current_fps: int = 60


func _ready() -> void:
	add_to_group("v3_hud")
	add_to_group("hud")
	_init_badge_style()
	_resolve_initial_references()
	current_fps = int(Engine.get_frames_per_second())
	_apply_all_labels()
	if _toast_panel:
		_toast_panel.visible = false


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel:
			_toast_panel.visible = false

	_fps_cooldown -= delta
	if _fps_cooldown <= 0.0:
		_fps_cooldown = 0.25
		current_fps = int(Engine.get_frames_per_second())

	if not auto_poll_scene:
		_apply_fps_label()
		return

	_discover_cooldown -= delta
	if _discover_cooldown <= 0.0:
		_discover_cooldown = 0.5
		_refresh_discovered_nodes()

	_poll_map_state()
	_poll_player_state()
	_poll_compass()
	_poll_time_of_day()
	_poll_district()
	_apply_all_labels()


## ---------------------------------------------------------------------------
## Public API (push-based updates for V3 world, player, or map scripts)
## ---------------------------------------------------------------------------

func bind_world(world_root: Node) -> void:
	_world_root = world_root
	_player_ref = null
	_env_ref = null
	_map_ref = null
	_refresh_discovered_nodes()


func set_district_name(district: String, landmark: String = "") -> void:
	var clean_district: String = district.strip_edges()
	var clean_landmark: String = landmark.strip_edges()
	if clean_landmark != "" and clean_landmark != clean_district:
		_district_override = "%s — %s" % [clean_district, clean_landmark] if clean_district != "" else clean_landmark
	else:
		_district_override = clean_district
	if _district_override != "":
		current_district_name = _district_override
	_apply_all_labels()


func clear_district_override() -> void:
	_district_override = ""


func set_character_name(char_name: String) -> void:
	_character_override = char_name.strip_edges()
	if _character_override != "":
		current_character_name = _character_override
	_apply_all_labels()


func set_locomotion_state(state_name: String) -> void:
	var normalized: String = _normalize_locomotion_state(state_name)
	_state_override = normalized
	current_locomotion_state = normalized
	_apply_all_labels()


func set_speed_mps(speed_mps: float) -> void:
	_speed_override = maxf(0.0, speed_mps)
	current_speed_mps = _speed_override
	if _speed_label:
		_speed_label.text = "%.1f m/s" % current_speed_mps


func set_time_preset(preset_label: String, clock_text: String = "") -> void:
	var clean_preset: String = preset_label.strip_edges()
	var clean_clock: String = clock_text.strip_edges()
	if clean_clock != "":
		_time_override = "%s · %s" % [clean_preset, clean_clock]
	else:
		_time_override = clean_preset
	if _time_override != "":
		current_time_preset = _time_override
	_apply_all_labels()


func set_compass_degrees(degrees: float) -> void:
	current_compass_heading = format_compass_heading(degrees)
	if _compass_label:
		_compass_label.text = current_compass_heading


func set_map_open(is_open: bool) -> void:
	if _is_map_open == is_open:
		return
	_is_map_open = is_open
	_update_hints_for_mode()


func show_toast(message: String, duration: float = 2.4) -> void:
	if _toast_label == null or _toast_panel == null:
		return
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_timer = maxf(0.4, duration)


func get_hud_snapshot() -> Dictionary:
	return {
		"district": current_district_name,
		"character": current_character_name,
		"locomotion_state": current_locomotion_state,
		"speed_mps": current_speed_mps,
		"time_preset": current_time_preset,
		"compass": current_compass_heading,
		"fps": current_fps,
		"map_open": _is_map_open,
		"hints": _hints_label.text if _hints_label else CONTROL_HINTS_PLAYING,
	}


static func format_compass_heading(degrees: float) -> String:
	var wrapped: float = fposmod(degrees, 360.0)
	var dirs: PackedStringArray = PackedStringArray(["N", "NE", "E", "SE", "S", "SW", "W", "NW"])
	var idx: int = int(floor((wrapped + 22.5) / 45.0)) % 8
	var deg_int: int = int(round(wrapped)) % 360
	return "%s · %03d°" % [dirs[idx], deg_int]


## ---------------------------------------------------------------------------
## Internal Discovery & Polling
## ---------------------------------------------------------------------------

func _init_badge_style() -> void:
	if _state_badge == null:
		return
	var existing: StyleBox = _state_badge.get_theme_stylebox("panel")
	if existing is StyleBoxFlat:
		_badge_style = (existing as StyleBoxFlat).duplicate() as StyleBoxFlat
	else:
		_badge_style = StyleBoxFlat.new()
		_badge_style.set_corner_radius_all(4)
	_state_badge.add_theme_stylebox_override("panel", _badge_style)


func _resolve_initial_references() -> void:
	if world_root_path != NodePath():
		_world_root = get_node_or_null(world_root_path)
	if _world_root == null:
		_world_root = get_parent()
	if player_path != NodePath():
		_player_ref = get_node_or_null(player_path)
	if environment_path != NodePath():
		_env_ref = get_node_or_null(environment_path)
	if map_overlay_path != NodePath():
		_map_ref = get_node_or_null(map_overlay_path)
	_refresh_discovered_nodes()


func _refresh_discovered_nodes() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	# 1. Active player discovery (supports GameContext autoload or V3 player groups/nodes).
	var gc: Node = tree.root.get_node_or_null("GameContext")
	if gc != null and gc.has_method("get_active_player"):
		var gc_player: Variant = gc.call("get_active_player")
		if gc_player is Node and is_instance_valid(gc_player):
			_player_ref = gc_player as Node

	if _player_ref == null or not is_instance_valid(_player_ref):
		for grp in ["v3_player", "player", "players"]:
			var found: Node = tree.get_first_node_in_group(grp)
			if found != null:
				_player_ref = found
				break

	if _player_ref == null or not is_instance_valid(_player_ref):
		var search_root: Node = _world_root if _world_root != null else tree.current_scene
		if search_root != null:
			_player_ref = _find_first_character_body(search_root)

	# 2. Environment / Day-Night cycle discovery.
	if _env_ref == null or not is_instance_valid(_env_ref):
		for grp in ["v3_day_night", "day_night_cycle", "harare_environment"]:
			var env_node: Node = tree.get_first_node_in_group(grp)
			if env_node != null:
				_env_ref = env_node
				break
	if _env_ref == null or not is_instance_valid(_env_ref):
		var search_root: Node = _world_root if _world_root != null else tree.current_scene
		if search_root != null:
			_env_ref = _find_node_with_any_property(
				search_root,
				["time_preset_name", "time_of_day", "current_time_preset", "auto_cycle_enabled"]
			)

	# 3. Map overlay discovery.
	if _map_ref == null or not is_instance_valid(_map_ref):
		for grp in ["v3_map", "harare_map", "map_overlay"]:
			var map_node: Node = tree.get_first_node_in_group(grp)
			if map_node != null:
				_map_ref = map_node
				break
	if _map_ref == null or not is_instance_valid(_map_ref):
		var search_root: Node = _world_root if _world_root != null else tree.current_scene
		if search_root != null:
			_map_ref = _find_node_by_name_hint(
				search_root,
				["V3TeleportMap", "TeleportMap", "HarareMap", "MapOverlay", "V3Map"]
			)


func _poll_map_state() -> void:
	if _map_ref == null or not is_instance_valid(_map_ref):
		return
	var map_open: bool = false
	if _map_ref.has_method("is_map_open"):
		map_open = bool(_map_ref.call("is_map_open"))
	elif "is_open" in _map_ref:
		map_open = bool(_map_ref.get("is_open"))
	elif _map_ref is CanvasItem:
		map_open = (_map_ref as CanvasItem).visible
	elif _map_ref is CanvasLayer:
		map_open = (_map_ref as CanvasLayer).visible
	if map_open != _is_map_open:
		_is_map_open = map_open
		_update_hints_for_mode()


func _poll_player_state() -> void:
	if _player_ref == null or not is_instance_valid(_player_ref):
		return

	# Character name
	if _character_override == "":
		var resolved_name: String = ""
		if _player_ref.has_method("get_active_character_name"):
			resolved_name = str(_player_ref.call("get_active_character_name"))
		elif _player_ref.has_method("get_character_name"):
			resolved_name = str(_player_ref.call("get_character_name"))
		elif "active_character_name" in _player_ref:
			resolved_name = str(_player_ref.get("active_character_name"))
		elif "character_name" in _player_ref:
			resolved_name = str(_player_ref.get("character_name"))
		else:
			resolved_name = _player_ref.name
		if resolved_name.strip_edges() != "":
			current_character_name = resolved_name.strip_edges()

	# Horizontal speed (m/s)
	if _speed_override < 0.0:
		if _player_ref.has_method("get_speed_mps"):
			current_speed_mps = maxf(0.0, float(_player_ref.call("get_speed_mps")))
		elif _player_ref is CharacterBody3D:
			var vel: Vector3 = (_player_ref as CharacterBody3D).velocity
			current_speed_mps = Vector2(vel.x, vel.z).length()

	# Locomotion state (Idle / Walk / Run / Slide / Crouch / Jump)
	if _state_override == "":
		var raw_state: String = ""
		if _player_ref.has_method("get_locomotion_state"):
			raw_state = str(_player_ref.call("get_locomotion_state"))
		elif "locomotion_state" in _player_ref:
			raw_state = str(_player_ref.get("locomotion_state"))
		elif "current_state" in _player_ref:
			raw_state = str(_player_ref.get("current_state"))
		elif "is_sliding" in _player_ref and bool(_player_ref.get("is_sliding")):
			raw_state = "Slide"
		elif "is_crouching" in _player_ref and bool(_player_ref.get("is_crouching")):
			raw_state = "Crouch"
		elif "crouching" in _player_ref and bool(_player_ref.get("crouching")):
			raw_state = "Crouch"
		elif _player_ref is CharacterBody3D:
			var body: CharacterBody3D = _player_ref as CharacterBody3D
			var horiz_speed: float = Vector2(body.velocity.x, body.velocity.z).length()
			if not body.is_on_floor() and absf(body.velocity.y) > 0.25:
				raw_state = "Jump"
			elif horiz_speed >= run_speed_threshold:
				raw_state = "Run"
			elif horiz_speed >= walk_speed_threshold:
				raw_state = "Walk"
			else:
				raw_state = "Idle"
		if raw_state != "":
			current_locomotion_state = _normalize_locomotion_state(raw_state)


func _poll_compass() -> void:
	var forward: Vector3 = Vector3.ZERO
	var vp: Viewport = get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam != null and is_instance_valid(cam):
		forward = -cam.global_transform.basis.z
	elif _player_ref is Node3D and is_instance_valid(_player_ref):
		forward = -(_player_ref as Node3D).global_transform.basis.z
	else:
		return

	var horiz: Vector2 = Vector2(forward.x, forward.z)
	if horiz.length_squared() < 0.0001:
		return
	var heading_deg: float = rad_to_deg(atan2(horiz.x, -horiz.y))
	current_compass_heading = format_compass_heading(heading_deg)


func _poll_time_of_day() -> void:
	if _time_override != "":
		return
	var source: Node = _env_ref if (_env_ref != null and is_instance_valid(_env_ref)) else _world_root
	if source == null or not is_instance_valid(source):
		return

	var preset_name: String = ""
	if source.has_method("get_current_preset_name"):
		preset_name = str(source.call("get_current_preset_name"))
	elif source.has_method("get_time_preset_name"):
		preset_name = str(source.call("get_time_preset_name"))
	elif "time_preset_name" in source:
		preset_name = str(source.get("time_preset_name"))
	elif "current_time_preset" in source:
		preset_name = str(source.get("current_time_preset"))

	var clock_str: String = ""
	if "time_of_day" in source:
		var tod: float = fposmod(float(source.get("time_of_day")), 24.0)
		var hrs: int = int(floor(tod))
		var mins: int = int(floor((tod - float(hrs)) * 60.0))
		clock_str = "%02d:%02d" % [hrs, mins]
		if preset_name == "":
			preset_name = _preset_name_from_hour(tod)

	if preset_name != "" and clock_str != "" and not preset_name.contains(":"):
		current_time_preset = "%s · %s" % [preset_name, clock_str]
	elif preset_name != "":
		current_time_preset = preset_name
	elif clock_str != "":
		current_time_preset = clock_str


func _poll_district() -> void:
	if _district_override != "":
		return

	for candidate in [_world_root, _map_ref]:
		if candidate != null and is_instance_valid(candidate):
			if candidate.has_method("get_current_district_name"):
				var d: String = str(candidate.call("get_current_district_name")).strip_edges()
				if d != "":
					current_district_name = d
					return
			elif "current_district_name" in candidate:
				var d2: String = str(candidate.get("current_district_name")).strip_edges()
				if d2 != "":
					current_district_name = d2
					return

	if _player_ref is Node3D and is_instance_valid(_player_ref):
		var p: Vector3 = (_player_ref as Node3D).global_position
		var best_name: String = current_district_name
		var best_dist_sq: float = INF
		for entry: Dictionary in FALLBACK_LANDMARKS:
			var lpos: Vector3 = entry.get("pos", Vector3.ZERO)
			var dx: float = p.x - lpos.x
			var dz: float = p.z - lpos.z
			var d_sq: float = dx * dx + dz * dz
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				best_name = str(entry.get("name", "Harare"))
		current_district_name = best_name


func _apply_all_labels() -> void:
	if _district_label:
		_district_label.text = current_district_name
	if _character_label:
		_character_label.text = current_character_name
	if _state_label:
		_state_label.text = current_locomotion_state.to_upper()
	if _speed_label:
		_speed_label.text = "%.1f m/s" % current_speed_mps
	if _badge_style:
		var accent: Color = STATE_COLORS.get(current_locomotion_state, STATE_COLORS["Idle"])
		_badge_style.bg_color = Color(accent.r, accent.g, accent.b, 0.22)
		_badge_style.border_color = Color(accent.r, accent.g, accent.b, 0.85)
		if _state_label:
			_state_label.add_theme_color_override("font_color", accent.lightened(0.28))
	if _compass_label:
		_compass_label.text = current_compass_heading
	if _time_label:
		_time_label.text = current_time_preset
	_apply_fps_label()
	_update_hints_for_mode()


func _apply_fps_label() -> void:
	if _fps_label:
		_fps_label.text = "%d FPS" % current_fps
		var fps_col: Color = Color(0.55, 0.88, 0.68, 0.92)
		if current_fps < 30:
			fps_col = Color(0.96, 0.45, 0.36, 0.95)
		elif current_fps < 50:
			fps_col = Color(0.95, 0.78, 0.32, 0.95)
		_fps_label.add_theme_color_override("font_color", fps_col)


func _update_hints_for_mode() -> void:
	if _hints_label:
		_hints_label.text = CONTROL_HINTS_MAP_OPEN if _is_map_open else CONTROL_HINTS_PLAYING


static func _normalize_locomotion_state(raw: String) -> String:
	var lower: String = raw.strip_edges().to_lower()
	if lower.contains("slide"):
		return "Slide"
	if lower.contains("crouch") or lower.contains("sneak") or lower.contains("duck"):
		return "Crouch"
	if lower.contains("jump") or lower.contains("air") or lower.contains("fall"):
		return "Jump"
	if lower.contains("run") or lower.contains("sprint"):
		return "Run"
	if lower.contains("walk") or lower.contains("move") or lower.contains("jog"):
		return "Walk"
	return "Idle"


static func _preset_name_from_hour(hour: float) -> String:
	if hour >= 5.25 and hour < 8.5:
		return "Dawn"
	if hour >= 8.5 and hour < 15.5:
		return "Midday"
	if hour >= 15.5 and hour < 18.75:
		return "Golden Hour"
	return "Night"


func _find_first_character_body(root: Node) -> Node:
	if root is CharacterBody3D:
		return root
	for child in root.get_children():
		var found: Node = _find_first_character_body(child)
		if found != null:
			return found
	return null


func _find_node_with_any_property(root: Node, props: Array[String]) -> Node:
	for p in props:
		if p in root:
			return root
	for child in root.get_children():
		var found: Node = _find_node_with_any_property(child, props)
		if found != null:
			return found
	return null


func _find_node_by_name_hint(root: Node, hints: Array[String]) -> Node:
	var n_lower: String = root.name.to_lower()
	for h in hints:
		if n_lower.contains(h.to_lower()):
			return root
	for child in root.get_children():
		var found: Node = _find_node_by_name_hint(child, hints)
		if found != null:
			return found
	return null
