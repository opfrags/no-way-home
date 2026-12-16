extends CanvasLayer
class_name V4HUD
## =============================================================================
## No Way Home (V4 — Full Harare Edition) — Clean, Unobtrusive Gameplay HUD
## -----------------------------------------------------------------------------
## Displays:
##   - Top-Left Card:
##       * Current Harare district (all 33 districts)
##       * Active mission objective
##       * Character name + color-coded locomotion/vehicle state badge
##         (IDLE / WALK / RUN / SLIDE / CROUCH / JUMP / DRIVING)
##       * Live speed (m/s on foot, km/h when driving a vehicle)
##       * Compass heading, Time of Day, and color-coded live FPS counter
##   - Top-Right Card:
##       * Cash (USD) formatted with thousands separator ($250 USD)
##       * ZRP Heat Stars (0–5 stars, flashing amber/red when wanted)
##       * Contextual prompt pill ([E] Enter / [F] Drive / [P] Burner Phone)
##   - Top-Center Toast: Transient notification banner.
##   - Bottom-Center Bar:
##       WASD Move | Shift Run | C Slide/Crouch | Space Jump | E Enter | F Drive | Q Map | P Phone | T Time | Tab Crew
## =============================================================================

const CONTROL_HINTS_PLAYING: String = (
	"WASD Move | Shift Run | C Slide/Crouch | Space Jump | E Enter | F Drive | Q Map | P Phone | T Time | Tab Crew"
)
const CONTROL_HINTS_DRIVING: String = (
	"W/S Drive·Brake | A/D Steer | Space Handbrake | F Exit Vehicle | Q Map | P Phone | T Time"
)
const CONTROL_HINTS_MAP_OPEN: String = (
	"Click Pin to Inspect | Double-Click / Enter to Teleport | Esc or Q Close Map"
)
const CONTROL_HINTS_PHONE_OPEN: String = (
	"Burner Phone Active | Click App or Mission | Esc or P Close Phone"
)

const STATE_COLORS: Dictionary = {
	"Idle": Color(0.58, 0.64, 0.72, 1.0),
	"Walk": Color(0.28, 0.80, 0.56, 1.0),
	"Run": Color(0.95, 0.72, 0.24, 1.0),
	"Slide": Color(0.96, 0.44, 0.24, 1.0),
	"Crouch": Color(0.66, 0.54, 0.96, 1.0),
	"Jump": Color(0.36, 0.74, 0.98, 1.0),
	"Driving": Color(0.24, 0.86, 0.96, 1.0),
}

@export_group("Optional Explicit References")
@export var world_root_path: NodePath
@export var player_path: NodePath
@export var environment_path: NodePath
@export var map_overlay_path: NodePath
@export var mission_manager_path: NodePath
@export var phone_ui_path: NodePath

@export_group("Behavior")
@export var auto_poll_scene: bool = true
@export var walk_speed_threshold: float = 0.35
@export var run_speed_threshold: float = 4.8

@onready var _district_label: Label = $SafeMargin/TopRow/TopLeftCard/CardPad/CardRow/InfoCol/DistrictLabel
@onready var _mission_label: Label = $SafeMargin/TopRow/TopLeftCard/CardPad/CardRow/InfoCol/MissionLabel
@onready var _character_label: Label = $SafeMargin/TopRow/TopLeftCard/CardPad/CardRow/InfoCol/IdentityRow/CharacterLabel
@onready var _state_badge: PanelContainer = $SafeMargin/TopRow/TopLeftCard/CardPad/CardRow/InfoCol/IdentityRow/StateBadge
@onready var _state_label: Label = $SafeMargin/TopRow/TopLeftCard/CardPad/CardRow/InfoCol/IdentityRow/StateBadge/StatePad/StateLabel
@onready var _speed_label: Label = $SafeMargin/TopRow/TopLeftCard/CardPad/CardRow/InfoCol/IdentityRow/SpeedLabel
@onready var _compass_label: Label = $SafeMargin/TopRow/TopLeftCard/CardPad/CardRow/InfoCol/MetaRow/CompassLabel
@onready var _time_label: Label = $SafeMargin/TopRow/TopLeftCard/CardPad/CardRow/InfoCol/MetaRow/TimeLabel
@onready var _fps_label: Label = $SafeMargin/TopRow/TopLeftCard/CardPad/CardRow/InfoCol/MetaRow/FpsLabel

@onready var _top_right_card: Control = $SafeMargin/TopRow/TopRightCard
@onready var _cash_label: Label = $SafeMargin/TopRow/TopRightCard/RightPad/RightCol/CashLabel
@onready var _heat_label: Label = $SafeMargin/TopRow/TopRightCard/RightPad/RightCol/HeatRow/HeatStarsLabel
@onready var _context_label: Label = $SafeMargin/TopRow/TopRightCard/RightPad/RightCol/ContextLabel

@onready var _hints_label: Label = $SafeMargin/BottomBarWrap/BottomBar/BarPad/HintsLabel
@onready var _toast_panel: PanelContainer = $SafeMargin/ToastWrap/ToastPanel
@onready var _toast_label: Label = $SafeMargin/ToastWrap/ToastPanel/ToastPad/ToastLabel

var _world_root: Node = null
var _player_ref: Node = null
var _env_ref: Node = null
var _map_ref: Node = null
var _mission_ref: Node = null
var _phone_ref: Node = null

var _district_override: String = ""
var _mission_override: String = ""
var _character_override: String = ""
var _state_override: String = ""
var _time_override: String = ""
var _speed_override: float = -1.0
var _cash_override: int = -1
var _heat_override: int = -1
var _context_override: String = ""

var _is_map_open: bool = false
var _is_phone_open: bool = false
var _is_driving: bool = false
var _active_vehicle_name: String = ""
var _toast_timer: float = 0.0
var _discover_cooldown: float = 0.0
var _fps_cooldown: float = 0.0
var _heat_flash_time: float = 0.0
var _badge_style: StyleBoxFlat = null

var current_district_name: String = "Central Harare CBD Core"
var current_mission_objective: String = "Explore Harare · Press P for Burner Phone"
var current_character_name: String = "Munashe"
var current_locomotion_state: String = "Idle"
var current_speed_mps: float = 0.0
var current_cash_usd: int = 250
var current_zrp_heat: int = 0
var current_time_preset: String = "Golden Hour · 16:30"
var current_compass_heading: String = "N · 000°"
var current_fps: int = 60


func _ready() -> void:
	call_deferred("_dedup_top_right_card")
	layer = 10
	add_to_group("v4_hud")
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

	_heat_flash_time += delta

	_fps_cooldown -= delta
	if _fps_cooldown <= 0.0:
		_fps_cooldown = 0.25
		current_fps = int(Engine.get_frames_per_second())

	if not auto_poll_scene:
		_apply_fps_label()
		_apply_heat_label()
		return

	_discover_cooldown -= delta
	if _discover_cooldown <= 0.0:
		_discover_cooldown = 0.5
		_refresh_discovered_nodes()

	_poll_overlay_states()
	_poll_player_and_vehicle()
	_poll_mission_economy_heat()
	_poll_compass()
	_poll_time_of_day()
	_poll_district()
	_apply_all_labels()


# =============================================================================
# Public Push API
# =============================================================================

func bind_world(world_root: Node) -> void:
	_world_root = world_root
	_player_ref = null
	_env_ref = null
	_map_ref = null
	_mission_ref = null
	_phone_ref = null
	_refresh_discovered_nodes()


func set_district_name(district: String, landmark: String = "") -> void:
	var cd: String = district.strip_edges()
	var cl: String = landmark.strip_edges()
	if cl != "" and cl != cd:
		_district_override = "%s — %s" % [cd, cl] if cd != "" else cl
	else:
		_district_override = cd
	if _district_override != "":
		current_district_name = _district_override
	_apply_all_labels()


func clear_district_override() -> void:
	_district_override = ""


func set_mission_objective(objective_text: String) -> void:
	_mission_override = objective_text.strip_edges()
	if _mission_override != "":
		current_mission_objective = _mission_override
	_apply_all_labels()


func set_cash_usd(amount: int) -> void:
	_cash_override = maxi(0, amount)
	current_cash_usd = _cash_override
	_apply_cash_label()


func set_zrp_heat(stars: int) -> void:
	_heat_override = clampi(stars, 0, 5)
	current_zrp_heat = _heat_override
	_apply_heat_label()


func set_character_name(char_name: String) -> void:
	_character_override = char_name.strip_edges()
	if _character_override != "":
		current_character_name = _character_override
	_apply_all_labels()


func set_locomotion_state(state_name: String) -> void:
	var norm: String = _normalize_locomotion_state(state_name)
	_state_override = norm
	current_locomotion_state = norm
	_is_driving = (norm == "Driving")
	_apply_all_labels()


func set_vehicle_state(driving: bool, vehicle_name: String = "") -> void:
	_is_driving = driving
	_active_vehicle_name = vehicle_name.strip_edges()
	if driving:
		current_locomotion_state = "Driving"
	_apply_all_labels()


func set_speed_mps(speed_mps: float) -> void:
	_speed_override = maxf(0.0, speed_mps)
	current_speed_mps = _speed_override
	_apply_speed_label()


func set_context_prompt(prompt_text: String) -> void:
	_context_override = prompt_text.strip_edges()
	_apply_context_label()


func set_time_preset(preset_label: String, clock_text: String = "") -> void:
	var cp: String = preset_label.strip_edges()
	var cc: String = clock_text.strip_edges()
	_time_override = ("%s · %s" % [cp, cc]) if (cc != "" and cp != "") else (cp if cp != "" else cc)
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


func set_phone_open(is_open: bool) -> void:
	if _is_phone_open == is_open:
		return
	_is_phone_open = is_open
	_update_hints_for_mode()


func show_toast(message: String, duration: float = 2.6) -> void:
	if _toast_label == null or _toast_panel == null:
		return
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_timer = maxf(0.4, duration)


func get_hud_snapshot() -> Dictionary:
	return {
		"district": current_district_name,
		"mission_objective": current_mission_objective,
		"cash_usd": current_cash_usd,
		"zrp_heat": current_zrp_heat,
		"character": current_character_name,
		"locomotion_state": current_locomotion_state,
		"is_driving": _is_driving,
		"speed_mps": current_speed_mps,
		"speed_kmh": current_speed_mps * 3.6,
		"time_preset": current_time_preset,
		"compass": current_compass_heading,
		"fps": current_fps,
		"map_open": _is_map_open,
		"phone_open": _is_phone_open,
		"hints": _hints_label.text if _hints_label else CONTROL_HINTS_PLAYING,
	}


static func format_compass_heading(degrees: float) -> String:
	var wrapped: float = fposmod(degrees, 360.0)
	var dirs: PackedStringArray = PackedStringArray(["N", "NE", "E", "SE", "S", "SW", "W", "NW"])
	var idx: int = int(floor((wrapped + 22.5) / 45.0)) % 8
	var deg_int: int = int(round(wrapped)) % 360
	return "%s · %03d°" % [dirs[idx], deg_int]


static func format_usd(amount: int) -> String:
	var s: String = str(maxi(0, amount))
	var out: String = ""
	var count: int = 0
	for i: int in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return "$%s USD" % out


# =============================================================================
# Internal Discovery & Polling
# =============================================================================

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
	if mission_manager_path != NodePath():
		_mission_ref = get_node_or_null(mission_manager_path)
	if phone_ui_path != NodePath():
		_phone_ref = get_node_or_null(phone_ui_path)
	_refresh_discovered_nodes()


func _refresh_discovered_nodes() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var gc: Node = tree.root.get_node_or_null("GameContext")
	if gc != null and gc.has_method("get_active_player"):
		var gc_player: Variant = gc.call("get_active_player")
		if gc_player is Node and is_instance_valid(gc_player):
			_player_ref = gc_player as Node

	if _player_ref == null or not is_instance_valid(_player_ref):
		for grp in ["v4_player", "v3_player", "player", "players"]:
			var found: Node = tree.get_first_node_in_group(grp)
			if found != null:
				_player_ref = found
				break

	if _env_ref == null or not is_instance_valid(_env_ref):
		for grp in ["v4_day_night", "v3_day_night", "day_night_cycle", "harare_environment"]:
			var env_node: Node = tree.get_first_node_in_group(grp)
			if env_node != null:
				_env_ref = env_node
				break

	if _map_ref == null or not is_instance_valid(_map_ref):
		for grp in ["v4_map", "v3_map", "harare_map", "map_overlay"]:
			var map_node: Node = tree.get_first_node_in_group(grp)
			if map_node != null:
				_map_ref = map_node
				break

	if _mission_ref == null or not is_instance_valid(_mission_ref):
		for grp in ["v4_missions", "mission_manager", "missions", "economy", "wanted_system"]:
			var m_node: Node = tree.get_first_node_in_group(grp)
			if m_node != null:
				_mission_ref = m_node
				break

	if _phone_ref == null or not is_instance_valid(_phone_ref):
		for grp in ["v4_phone", "burner_phone", "phone_ui"]:
			var p_node: Node = tree.get_first_node_in_group(grp)
			if p_node != null:
				_phone_ref = p_node
				break


func _poll_overlay_states() -> void:
	if _map_ref != null and is_instance_valid(_map_ref):
		var map_open: bool = false
		if _map_ref.has_method("is_map_open"):
			map_open = bool(_map_ref.call("is_map_open"))
		elif "is_open" in _map_ref:
			map_open = bool(_map_ref.get("is_open"))
		elif _map_ref is CanvasLayer:
			map_open = (_map_ref as CanvasLayer).visible
		_is_map_open = map_open

	if _phone_ref != null and is_instance_valid(_phone_ref):
		var phone_open: bool = false
		if _phone_ref.has_method("is_phone_open"):
			phone_open = bool(_phone_ref.call("is_phone_open"))
		elif "is_open" in _phone_ref:
			phone_open = bool(_phone_ref.get("is_open"))
		elif _phone_ref is CanvasLayer:
			phone_open = (_phone_ref as CanvasLayer).visible
		_is_phone_open = phone_open


func _poll_player_and_vehicle() -> void:
	if _player_ref == null or not is_instance_valid(_player_ref):
		return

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
		if resolved_name.strip_edges() != "":
			current_character_name = resolved_name.strip_edges()

	# Vehicle check
	var driving_now: bool = false
	if _player_ref.has_method("is_driving"):
		driving_now = bool(_player_ref.call("is_driving"))
	elif "is_driving" in _player_ref:
		driving_now = bool(_player_ref.get("is_driving"))
	elif "in_vehicle" in _player_ref:
		driving_now = bool(_player_ref.get("in_vehicle"))
	_is_driving = driving_now

	if _speed_override < 0.0:
		if _player_ref.has_method("get_speed_mps"):
			current_speed_mps = maxf(0.0, float(_player_ref.call("get_speed_mps")))
		elif _player_ref is CharacterBody3D:
			var vel: Vector3 = (_player_ref as CharacterBody3D).velocity
			current_speed_mps = Vector2(vel.x, vel.z).length()

	if _state_override == "":
		if _is_driving:
			current_locomotion_state = "Driving"
		else:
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
			elif _player_ref is CharacterBody3D:
				var body: CharacterBody3D = _player_ref as CharacterBody3D
				var hs: float = Vector2(body.velocity.x, body.velocity.z).length()
				if not body.is_on_floor() and absf(body.velocity.y) > 0.25:
					raw_state = "Jump"
				elif hs >= run_speed_threshold:
					raw_state = "Run"
				elif hs >= walk_speed_threshold:
					raw_state = "Walk"
				else:
					raw_state = "Idle"
			if raw_state != "":
				current_locomotion_state = _normalize_locomotion_state(raw_state)


func _poll_mission_economy_heat() -> void:
	var sources: Array[Node] = []
	for s in [_mission_ref, _world_root, _player_ref, _phone_ref]:
		if s != null and is_instance_valid(s):
			sources.append(s)

	if _mission_override == "":
		for src: Node in sources:
			if src.has_method("get_active_objective"):
				var obj: String = str(src.call("get_active_objective")).strip_edges()
				if obj != "":
					current_mission_objective = obj
					break
			elif "active_objective" in src:
				var obj2: String = str(src.get("active_objective")).strip_edges()
				if obj2 != "":
					current_mission_objective = obj2
					break

	if _cash_override < 0:
		for src: Node in sources:
			if src.has_method("get_cash_usd"):
				current_cash_usd = maxi(0, int(src.call("get_cash_usd")))
				break
			elif "cash_usd" in src:
				current_cash_usd = maxi(0, int(src.get("cash_usd")))
				break

	if _heat_override < 0:
		for src: Node in sources:
			if src.has_method("get_zrp_heat"):
				current_zrp_heat = clampi(int(src.call("get_zrp_heat")), 0, 5)
				break
			elif "zrp_heat" in src:
				current_zrp_heat = clampi(int(src.get("zrp_heat")), 0, 5)
				break
			elif "wanted_level" in src:
				current_zrp_heat = clampi(int(src.get("wanted_level")), 0, 5)
				break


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
	current_compass_heading = format_compass_heading(rad_to_deg(atan2(horiz.x, -horiz.y)))


func _poll_time_of_day() -> void:
	if _time_override != "":
		return
	var source: Node = _env_ref if (_env_ref != null and is_instance_valid(_env_ref)) else _world_root
	if source == null or not is_instance_valid(source):
		return
	var preset_name: String = ""
	if source.has_method("get_current_preset_name"):
		preset_name = str(source.call("get_current_preset_name"))
	elif "time_preset_name" in source:
		preset_name = str(source.get("time_preset_name"))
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
	for candidate in [_map_ref, _world_root]:
		if candidate != null and is_instance_valid(candidate):
			if candidate.has_method("get_current_district_name"):
				var d: String = str(candidate.call("get_current_district_name")).strip_edges()
				if d != "":
					current_district_name = d
					return


# =============================================================================
# Label Application
# =============================================================================

func _apply_all_labels() -> void:
	if _district_label:
		_district_label.text = current_district_name
	if _mission_label:
		_mission_label.text = "OBJ: %s" % current_mission_objective
	if _character_label:
		var label_txt: String = current_character_name
		if _is_driving and _active_vehicle_name != "":
			label_txt = "%s · %s" % [current_character_name, _active_vehicle_name]
		_character_label.text = label_txt
	if _state_label:
		_state_label.text = current_locomotion_state.to_upper()
	_apply_speed_label()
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
	_apply_cash_label()
	_apply_heat_label()
	_apply_context_label()
	_apply_fps_label()
	_update_hints_for_mode()


func _apply_speed_label() -> void:
	if _speed_label == null:
		return
	if _is_driving:
		_speed_label.text = "%.0f km/h" % (current_speed_mps * 3.6)
	else:
		_speed_label.text = "%.1f m/s" % current_speed_mps


func _apply_cash_label() -> void:
	if _cash_label:
		_cash_label.text = format_usd(current_cash_usd)


func _apply_heat_label() -> void:
	if _heat_label == null:
		return
	var filled: String = ""
	for i: int in 5:
		filled += "★" if i < current_zrp_heat else "☆"
		if i < 4:
			filled += " "
	_heat_label.text = "ZRP  %s" % filled
	if current_zrp_heat <= 0:
		_heat_label.add_theme_color_override("font_color", Color(0.55, 0.62, 0.72, 0.78))
	else:
		var flash_red: bool = sin(_heat_flash_time * 7.0) >= 0.0
		var col: Color = Color(0.98, 0.32, 0.30, 1.0) if flash_red else Color(0.32, 0.62, 1.0, 1.0)
		_heat_label.add_theme_color_override("font_color", col)


func _apply_context_label() -> void:
	if _context_label == null:
		return
	if _context_override != "":
		_context_label.text = _context_override
		_context_label.visible = true
	else:
		_context_label.visible = false


func _apply_fps_label() -> void:
	if _fps_label == null:
		return
	_fps_label.text = "%d FPS" % current_fps
	var fps_col: Color = Color(0.55, 0.88, 0.68, 0.92)
	if current_fps < 30:
		fps_col = Color(0.96, 0.45, 0.36, 0.95)
	elif current_fps < 50:
		fps_col = Color(0.95, 0.78, 0.32, 0.95)
	_fps_label.add_theme_color_override("font_color", fps_col)


func _update_hints_for_mode() -> void:
	if _hints_label == null:
		return
	if _is_map_open:
		_hints_label.text = CONTROL_HINTS_MAP_OPEN
	elif _is_phone_open:
		_hints_label.text = CONTROL_HINTS_PHONE_OPEN
	elif _is_driving:
		_hints_label.text = CONTROL_HINTS_DRIVING
	else:
		_hints_label.text = CONTROL_HINTS_PLAYING


static func _normalize_locomotion_state(raw: String) -> String:
	var lower: String = raw.strip_edges().to_lower()
	if lower.contains("driv") or lower.contains("vehicle") or lower.contains("car"):
		return "Driving"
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


func _dedup_top_right_card() -> void:
	if is_instance_valid(_top_right_card):
		var tree := get_tree()
		if tree != null and tree.current_scene != null and tree.current_scene.find_child("V4GameplayDirector", true, false) != null:
			_top_right_card.visible = false
